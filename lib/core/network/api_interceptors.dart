import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../storage/secure_storage_service.dart';

/// Attaches Bearer access tokens and logs requests/errors without exposing
/// sensitive credentials or tokens.
class AuthInterceptor extends Interceptor {
  AuthInterceptor({required SecureStorageService storageService})
    : _storageService = storageService;

  final SecureStorageService _storageService;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final token = await _storageService.getAccessToken();
    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    if (kDebugMode) {
      debugPrint('[API] --> ${options.method} ${options.path}');
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        '[API] <-- ${response.statusCode} ${response.requestOptions.path} -> ${response.data}',
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        '[API] ERR ${err.response?.statusCode ?? err.type.name} '
        '${err.requestOptions.path} -> ${err.response?.data ?? err.message}',
      );
    }
    handler.next(err);
  }
}
