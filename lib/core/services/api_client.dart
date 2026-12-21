import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:opalmer_education/core/constants/api_constants.dart';
import 'package:opalmer_education/core/services/secure_storage_service.dart';

class ApiClient {
  final Dio _dio = Dio();
  final SecureStorageService _storage = SecureStorageService();
  late final Uri _apiBaseUri;
  late final Uri _apiOriginUri;

  ApiClient() {
    debugPrint('ApiClient: Initializing with baseUrl: ${ApiConstants.baseUrl}');
    _dio.options.baseUrl = ApiConstants.baseUrl;
    _apiBaseUri = Uri.parse(ApiConstants.baseUrl);
    _apiOriginUri = Uri.parse(ApiConstants.apiOrigin);
    _dio.options.connectTimeout = const Duration(seconds: 60);
    _dio.options.receiveTimeout = const Duration(seconds: 60);

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final pathUri = Uri.tryParse(options.path);
          final isAbsolutePath =
              pathUri != null && pathUri.hasScheme && pathUri.host.isNotEmpty;
          final isExternalPath =
              isAbsolutePath &&
              pathUri.host != _apiBaseUri.host &&
              pathUri.host != _apiOriginUri.host;

          if (isAbsolutePath) {
            options.baseUrl = '';
          }

          final token = await _storage.getToken();
          final requestUri = options.uri;
          final isApiRequest =
              !isExternalPath &&
              (requestUri.host.isEmpty ||
                  requestUri.host == _apiBaseUri.host ||
                  requestUri.host == _apiOriginUri.host);
          if (isApiRequest && token != null) {
            options.headers['Authorization'] = 'Bearer $token';
          }

          debugPrint(
            'ApiClient: [${options.method}] REQUEST to: ${options.uri}',
          );
          return handler.next(options);
        },
        onResponse: (response, handler) {
          debugPrint(
            'ApiClient: [${response.requestOptions.method}] RESPONSE from: ${response.requestOptions.uri}',
          );
          debugPrint(
            'ApiClient: [${response.requestOptions.method}] Status Code: ${response.statusCode}',
          );
          return handler.next(response);
        },
        onError: (DioException e, handler) {
          debugPrint(
            'ApiClient: [${e.requestOptions.method}] ERROR from: ${e.requestOptions.uri}',
          );
          debugPrint(
            'ApiClient: [${e.requestOptions.method}] Message: ${e.message}',
          );

          if (e.response?.statusCode == 401) {
            // Handle token expiration - e.g., redirect to login or refresh token
          }
          return handler.next(e);
        },
      ),
    );
  }

  Dio get dio => _dio;

  /// Turns a failed request into a message a person can act on: the
  /// server's own `message` when it sent one, otherwise a reason based on
  /// the kind of failure, otherwise [fallback].
  static String errorMessage(
    Object error, {
    String fallback = 'Something went wrong. Please try again.',
  }) {
    if (error is! DioException) return fallback;
    final body = error.response?.data;
    if (body is Map && body['message'] is String) {
      final message = (body['message'] as String).trim();
      if (message.isNotEmpty) return message;
    }
    switch (error.response?.statusCode) {
      case 401:
        return 'Your session has expired. Please sign in again.';
      case 403:
        return 'You do not have permission to do this.';
      case 404:
        return 'This item was not found. It may have been deleted.';
    }
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return 'The request timed out. Check your connection and retry.';
      case DioExceptionType.connectionError:
        return 'Unable to connect. Check your internet connection and retry.';
      default:
        return fallback;
    }
  }

  // Generic request methods for convenience
  Future<Response> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      return await _dio.get(path, queryParameters: queryParameters);
    } catch (e) {
      rethrow;
    }
  }

  Future<Response> post(String path, {dynamic data, Options? options}) async {
    try {
      return await _dio.post(path, data: data, options: options);
    } catch (e) {
      rethrow;
    }
  }

  Future<Response> put(String path, {dynamic data}) async {
    try {
      return await _dio.put(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  Future<Response> patch(String path, {dynamic data}) async {
    try {
      return await _dio.patch(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  Future<Response> delete(String path) async {
    try {
      return await _dio.delete(path);
    } catch (e) {
      rethrow;
    }
  }
}
