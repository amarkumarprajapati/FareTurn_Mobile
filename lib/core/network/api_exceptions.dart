import 'package:dio/dio.dart';

/// Typed API exception for clean, safe error handling across repositories and UI.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
  });

  final String message;
  final int? statusCode;
  final String? code;

  factory ApiException.fromDioException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          message: 'Request timed out. Please check your internet connection.',
          code: 'TIMEOUT',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          message: 'Unable to connect. Please check your internet connection.',
          code: 'NETWORK_ERROR',
        );
      case DioExceptionType.badResponse:
        final statusCode = error.response?.statusCode;
        final data = error.response?.data;
        String serverMessage = 'Something went wrong. Please try again.';
        String? serverCode;
        if (data is Map<String, dynamic>) {
          final raw = (data['message'] ?? data['error'])?.toString().trim();
          if (raw != null && raw.isNotEmpty && !_leaksInternalInfo(raw)) {
            serverMessage = raw;
          }
          serverCode = data['code']?.toString();
        }
        return ApiException(
          message: serverMessage,
          statusCode: statusCode,
          code: serverCode ?? 'ERROR',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          message: 'Request was cancelled.',
          code: 'CANCELLED',
        );
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return const ApiException(
          message: 'Unable to complete your request. Please try again.',
          code: 'UNKNOWN',
        );
    }
  }

  static bool _leaksInternalInfo(String text) {
    return RegExp(
      r'https?://|\b\d{1,3}(?:\.\d{1,3}){3}\b|localhost|:\d{2,5}\b|exception|socket|errno',
      caseSensitive: false,
    ).hasMatch(text);
  }

  @override
  String toString() => message;
}
