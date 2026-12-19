import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../app/constants/app_config.dart';

typedef Json = Map<String, dynamic>;

class ConnectError implements Exception {
  const ConnectError(this.message, {this.status, this.code});

  final String message;
  final int? status;
  final String? code;

  @override
  String toString() => message;
}

final connectApiProvider = Provider<ConnectApi>((ref) {
  final api = ConnectApi();
  ref.onDispose(api.dispose);
  return api;
});

class ConnectApi extends ChangeNotifier {
  ConnectApi({
    Dio? client,
    FlutterSecureStorage storage = const FlutterSecureStorage(),
  }) : _storage = storage,
       _client =
           client ??
           Dio(
             BaseOptions(
               baseUrl: AppConfig.apiBaseUrl,
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
               sendTimeout: const Duration(seconds: 15),
               contentType: Headers.jsonContentType,
               headers: {'Accept': Headers.jsonContentType},
             ),
           ) {
    initialized = _restore();
  }

  static const _sessionKey = 'bus_connect_group_session_v1';
  final FlutterSecureStorage _storage;
  final Dio _client;
  Json? _session;
  Json? profile;
  Future<void>? _refreshing;
  late final Future<void> initialized;
  bool ready = false;
  bool _disposed = false;
  String? startupError;

  String? get _access => _session?['accessToken'] as String?;
  String? get accessToken => _access;
  String? get _refreshToken => _session?['refreshToken'] as String?;

  Uri webSocketUri(String path, {Map<String, String>? query}) {
    final base = Uri.parse(_client.options.baseUrl);
    final scheme = base.scheme == 'https' ? 'wss' : 'ws';
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    final combinedPath = '${base.path.replaceAll(RegExp(r'/+$'), '')}$normalizedPath';
    return base.replace(
      scheme: scheme,
      path: combinedPath,
      queryParameters: query == null || query.isEmpty ? null : query,
    );
  }

  Future<void> _restore() async {
    try {
      final saved = await _storage.read(key: _sessionKey);
      if (saved != null) {
        final decoded = jsonDecode(saved) as Json;
        if (decoded['server'] == _client.options.baseUrl) {
          _session = decoded;
          profile = await get('/me');
        }
      }
    } catch (error) {
      startupError = error is ConnectError
          ? error.message
          : 'Unable to restore your session.';
    } finally {
      ready = true;
      _publish();
    }
  }

  void _publish() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _client.close(force: true);
    super.dispose();
  }

  Future<void> _save(Json session) async {
    if (session['accessToken'] is! String ||
        session['refreshToken'] is! String) {
      throw const ConnectError('The server returned an incomplete session.');
    }
    final stored = {...session, 'server': _client.options.baseUrl};
    await _storage.write(key: _sessionKey, value: jsonEncode(stored));
    _session = stored;
  }

  Future<void> _clear() async {
    _session = null;
    profile = null;
    try {
      await _storage.delete(key: _sessionKey);
    } finally {
      _publish();
    }
  }

  Future<void> register(String name, String phone, String password) async {
    await request(
      'POST',
      '/auth/register',
      authenticated: false,
      data: {'name': name, 'phone': phone, 'password': password},
    );
  }

  Future<void> login(String phone, String password) async {
    final session = await request(
      'POST',
      '/auth/login',
      authenticated: false,
      data: {'phone': phone, 'password': password},
    );
    await _save(session);
    try {
      profile = await get('/me');
    } catch (_) {
      await _clear();
      rethrow;
    }
    startupError = null;
    _publish();
  }

  Future<void> logout() async {
    await _refreshing;
    final token = _refreshToken;
    if (token != null) {
      await request(
        'POST',
        '/auth/logout',
        authenticated: false,
        data: {'refreshToken': token},
      );
    }
    await _clear();
  }

  Future<void> _rotate() async {
    try {
      final token = _refreshToken;
      if (token == null)
        throw const ConnectError('Please sign in again.', status: 401);
      final rotated = await request(
        'POST',
        '/auth/refresh',
        authenticated: false,
        data: {'refreshToken': token},
      );
      await _save(rotated);
    } on ConnectError catch (error) {
      if (error.status == 401 || error.status == 403) await _clear();
      rethrow;
    }
  }

  Uri checkoutUri(String path) {
    return Uri.parse(
      _client.options.baseUrl.replaceFirst(RegExp(r'/$'), '') + path,
    );
  }

  Future<Json> get(String path, {Map<String, dynamic>? query}) =>
      request('GET', path, query: query);

  Future<Json> request(
    String method,
    String path, {
    Map<String, dynamic>? query,
    Json? data,
    bool authenticated = true,
  }) async {
    Future<Json> send(String? token) async {
      try {
        final response = await _client.request<dynamic>(
          path,
          data: data,
          queryParameters: query,
          options: Options(
            method: method,
            headers: {
              if (authenticated && token != null)
                'Authorization': 'Bearer $token',
            },
          ),
        );
        if (response.statusCode == 204) return {};
        if (response.data case final Json json) return json;
        throw const ConnectError('The server returned an unexpected response.');
      } on DioException catch (error) {
        final response = error.response;
        final body = response?.data;
        final envelope = body is Json ? body['error'] : null;
        final rawMessage = envelope is Json
            ? envelope['message'] as String?
            : null;
        final safeMessage = _safeErrorMessage(rawMessage);
        final status = response?.statusCode;
        final retryAfter = response?.headers.value('retry-after');
        final fallback = response == null
            ? 'Unable to connect. Please check your internet connection and try again.'
            : status == 401
            ? 'Please check your credentials and try again.'
            : status == 429
            ? (retryAfter != null
                  ? 'Too many attempts. Please try again in $retryAfter seconds.'
                  : 'Too many attempts. Please wait a moment and try again.')
            : 'Something went wrong. Please try again.';
        throw ConnectError(
          safeMessage ?? fallback,
          status: status,
          code: envelope is Json ? envelope['code'] as String? : null,
        );
      }
    }

    final token = _access;
    try {
      return await send(token);
    } on ConnectError catch (error) {
      if (!authenticated || error.status != 401 || _refreshToken == null)
        rethrow;
      if (token == _access) {
        final refreshing = _refreshing ??= _rotate();
        try {
          await refreshing;
        } finally {
          if (identical(_refreshing, refreshing)) _refreshing = null;
        }
      }
      return send(_access);
    }
  }

  static String? _safeErrorMessage(String? message) {
    final trimmed = message?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final leaksInternalInfo = RegExp(
      r'https?://|\b\d{1,3}(?:\.\d{1,3}){3}\b|localhost|:\d{2,5}\b|exception|socket|errno',
      caseSensitive: false,
    ).hasMatch(trimmed);
    return leaksInternalInfo ? null : trimmed;
  }
}
