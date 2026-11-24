/// Dio client with automatic JWT attach + transparent token refresh.
///
/// Server response convention (see backend/api/core/exceptions.py):
///   success responses: free-form JSON
///   error responses:   {"success": false, "error": {"status","message","code","errors"}}
library;

import "package:dio/dio.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "api_endpoints.dart";
import "auth_storage.dart";

/// Typed error thrown by every #[unwrap]ped call.
class ApiException implements Exception {
  ApiException(this.status, this.message, [this.fieldErrors = const {}, this.code]);

  final int status;
  final String message;
  final Map<String, dynamic> fieldErrors;

  /// Machine-readable error code from the API (e.g. CART_RESTAURANT_CONFLICT,
  /// IDEMPOTENCY_KEY_REQUIRED). Null for network/transport failures.
  final String? code;

  bool get isAuthError => status == 401 || status == 403;

  /// First server message for a named field, if any.
  String? fieldError(String field) {
    final value = fieldErrors[field];
    if (value is List && value.isNotEmpty) return value.first.toString();
    if (value is String) return value;
    return null;
  }

  @override
  String toString() => message;
}

/// Normalizes a DioError (network layer) into a clean ApiException.
ApiException _fromDio(DioException err) {
  final resp = err.response;
  final data = resp?.data;

  // Server answered with our error envelope.
  if (data is Map && data["success"] == false) {
    final error = (data["error"] ?? const {}) as Map;
    final errors = error["errors"];
    return ApiException(
      resp?.statusCode ?? 500,
      (error["message"] ?? "Something went wrong.").toString(),
      errors is Map ? Map<String, dynamic>.from(errors) : const {},
      error["code"] as String?,
    );
  }

  final status = resp?.statusCode;
  if (status != null) {
    // The server answered, but not with the API's error envelope (debug
    // page, HTML 502, a different service on the port, ...). Surface the
    // status instead of a misleading "network error".
    if (status >= 500) {
      return ApiException(
          status, "The CabaGo server hit an error ($status). Check the backend console.");
    }
    final snippet = data is String
        ? data.replaceAll(RegExp(r"<[^>]*>"), " ").replaceAll(RegExp(r"\s+"), " ").trim()
        : "";
    if (status == 404) {
      return ApiException(status,
          "Endpoint not found ($status). Is the CabaGo API running on the expected port?");
    }
    return ApiException(
        status,
        snippet.isEmpty
            ? "Unexpected response from the server ($status)."
            : "Unexpected response from the server ($status): ${snippet.length > 120 ? "${snippet.substring(0, 120)}…" : snippet}");
  }

  switch (err.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return ApiException(0,
          "The server took too long to respond. Check your connection.");
    case DioExceptionType.connectionError:
    case DioExceptionType.unknown:
      // On Flutter web a refused connection / blocked CORS request also
      // lands here. Every loopback spelling has already been tried by
      // _ResilienceInterceptor, so the backend really is not answering.
      return ApiException(0,
          "Can't reach the CabaGo server. Make sure the backend is running (`python run.py`) and try again.");
    default:
      return ApiException(
          resp?.statusCode ?? 0, "Network error. Please try again.");
  }
}

dynamic _unwrap(Response response) {
  final data = response.data;
  if (data is Map && data["success"] == false) {
    final error = (data["error"] ?? const {}) as Map;
    final errors = error["errors"];
    throw ApiException(
      response.statusCode ?? 500,
      (error["message"] ?? "Request failed.").toString(),
      errors is Map ? Map<String, dynamic>.from(errors) : const {},
      error["code"] as String?,
    );
  }
  return data;
}

/// Keeps the app online no matter which loopback spelling the current
/// machine/browser accepts.
///
/// A refused connection (`connectionError` / timeout) means we never reached
/// the server, so the first thing to try is the *other* host spellings —
/// `localhost` vs `127.0.0.1` vs `[::1]` behave differently across Windows,
/// Chrome profiles and proxy settings. The first one that answers becomes
/// [ApiConfig.activeBaseUrl] and every later request uses it directly.
///
/// If no spelling answers we fall back to a short backoff on the active host,
/// which covers a backend that was still booting.
///
/// Only transport-level errors are handled here. Real HTTP answers (4xx/5xx)
/// pass straight through — retrying a wrong password or a validation error
/// would be pointless and would double-send OTP emails.
class _ResilienceInterceptor extends Interceptor {
  _ResilienceInterceptor(this._dio);

  final Dio _dio;
  static const _delaysMs = [250, 500, 1000, 1500];

  /// Only genuine transport failures are retried. An `unknown` error can
  /// also be a thrown application/fake-adapter error (tests), so for that
  /// type we require a network-shaped message before retrying — otherwise
  /// we would slow tests and re-run non-idempotent logic pointlessly.
  bool _isRetryable(DioException err) {
    switch (err.type) {
      case DioExceptionType.connectionError:
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return true;
      case DioExceptionType.unknown:
        if (err.response != null) return false;
        final msg = err.error?.toString().toLowerCase() ?? "";
        return msg.contains("socketexception") ||
            msg.contains("xmlhttprequest") ||
            msg.contains("failed to load") ||
            msg.contains("failed to fetch") ||
            msg.contains("connection") ||
            msg.contains("network") ||
            msg.contains("timed out");
      default:
        return false;
    }
  }

  /// Hosts to try, excluding [current], most-likely first.
  List<String> _otherHosts(String current) {
    final out = <String>[];
    for (final host in [
      ApiConfig.activeBaseUrl,
      ApiConfig.baseUrl,
      ...ApiConfig.fallbackBaseUrls,
    ]) {
      if (host != current && !out.contains(host)) out.add(host);
    }
    return out;
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (!_isRetryable(err) ||
        err.requestOptions.extra["_resilience"] == true) {
      return handler.next(err);
    }

    final options = err.requestOptions;
    // Guard so the nested fetch() does not recurse into another loop.
    options.extra["_resilience"] = true;
    final originalBase = options.baseUrl;

    // 1) Try the other loopback spellings immediately.
    for (final host in _otherHosts(originalBase)) {
      options.baseUrl = host;
      try {
        final response = await _dio.fetch(options);
        // Remember the host that works; later requests skip dead ones.
        ApiConfig.activeBaseUrl = host;
        return handler.resolve(response);
      } on DioException {
        // Keep trying the next spelling.
      }
    }

    // 2) Backoff retries on whichever host is currently known good.
    options.baseUrl = ApiConfig.activeBaseUrl;
    for (final delay in _delaysMs) {
      await Future<void>.delayed(Duration(milliseconds: delay));
      try {
        final response = await _dio.fetch(options);
        return handler.resolve(response);
      } on DioException {
        // Keep retrying with the next backoff step.
      }
    }

    options.baseUrl = originalBase;
    handler.next(err);
  }
}

class ApiClient {
  ApiClient._internal() {
    dio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 25),
      // Default validateStatus (2xx only): any 4xx/5xx must surface as a
      // DioException so _AuthInterceptor.onError can catch 401s and run the
      // token refresh. The helpers convert those DioExceptions back into
      // ApiExceptions (with the server's message + field errors).
    ));
    dio.interceptors
      ..add(_ResilienceInterceptor(dio))
      ..add(_AuthInterceptor(this));
  }

  late final Dio dio;

  static final ApiClient instance = ApiClient._internal();

  // ---- typed call helpers -----------------------------------------
  Future<dynamic> get(String path,
      {Map<String, dynamic>? query, Map<String, String>? headers}) async {
    try {
      return _unwrap(await dio.get(path,
          queryParameters: query,
          options: Options(headers: headers, responseType: ResponseType.json)));
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  Future<dynamic> post(String path,
      {Object? body, Map<String, String>? headers}) async {
    try {
      return _unwrap(await dio.post(path,
          data: body,
          options: Options(headers: headers, responseType: ResponseType.json)));
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  Future<dynamic> patch(String path, {Object? body}) async {
    try {
      return _unwrap(await dio.patch(path,
          data: body, options: Options(responseType: ResponseType.json)));
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  Future<dynamic> delete(String path, {Object? body}) async {
    try {
      return _unwrap(await dio.delete(path,
          data: body, options: Options(responseType: ResponseType.json)));
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  /// multipart upload: POST /uploads (file + folder fields).
  Future<dynamic> upload(String path,
      {required String filePath, required String folder, String? fieldName}) async {
    try {
      final form = FormData.fromMap({
        "folder": folder,
        "file": await MultipartFile.fromFile(filePath),
      });
      return _unwrap(await dio.post(path, data: form));
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }

  /// multipart upload from memory — the web-safe path (P5): file pickers
  /// hand back bytes, and `MultipartFile.fromFile` needs `dart:io`.
  Future<dynamic> uploadBytes(String path,
      {required List<int> bytes,
      required String fileName,
      required String folder}) async {
    try {
      final form = FormData.fromMap({
        "folder": folder,
        "file": MultipartFile.fromBytes(bytes, filename: fileName),
      });
      return _unwrap(await dio.post(path, data: form));
    } on DioException catch (e) {
      throw _fromDio(e);
    }
  }
}

class _AuthInterceptor extends Interceptor {
  _AuthInterceptor(this.client);

  final ApiClient client;

  // Lock so parallel 401s trigger at most one refresh; the rest wait.
  bool _refreshing = false;
  final List<_PendingRetry> _waiting = [];

  @override
  void onRequest(
      RequestOptions options, RequestInterceptorHandler handler) async {
    final token = await AuthStorage.instance.access;
    if (token != null && !options.path.contains("/auth/refresh")) {
      options.headers["Authorization"] = "Bearer $token";
    }
    handler.next(options);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) async {
    if (err.response?.statusCode != 401) return handler.next(err);

    final options = err.requestOptions;
    // Never refresh-loop: login/refresh failures and retried requests.
    final canRefresh = !(options.extra["retried"] ?? false) &&
        !options.path.contains("/auth/refresh") &&
        !options.path.contains("/auth/login");
    if (!canRefresh) return handler.next(err);

    if (_refreshing) {
      _waiting.add(_PendingRetry(options, handler));
      return;
    }

    _refreshing = true;
    try {
      final refresh = await AuthStorage.instance.refresh;
      if (refresh == null) {
        await AuthStorage.instance.clearTokens();
        return handler.next(err);
      }
      final refreshDio = Dio(BaseOptions(
          baseUrl: ApiConfig.activeBaseUrl, validateStatus: (c) => true));
      final resp = await refreshDio.post(
        ApiEndpoints.refresh,
        options: Options(headers: {"Authorization": "Bearer $refresh"}),
      );
      final body = resp.data;
      final access = body is Map ? body["access_token"] as String? : null;
      if (access == null) {
        // Refresh token rejected → session is over.
        await AuthStorage.instance.clearTokens();
        return handler.next(err);
      }
      await AuthStorage.instance.save(access: access, refresh: refresh);

      // Wake every queued request with the new token.
      for (final pending in _waiting) {
        final retryOptions = pending.options
          ..extra["retried"] = true
          ..headers["Authorization"] = "Bearer $access";
        try {
          final retried = await client.dio.fetch(retryOptions);
          pending.handler.resolve(retried);
        } on DioException catch (e) {
          pending.handler.next(e);
        }
      }
      _waiting.clear();

      options
        ..extra["retried"] = true
        ..headers["Authorization"] = "Bearer $access";
      final retried = await client.dio.fetch(options);
      handler.resolve(retried);
    } on DioException catch (refreshErr) {
      await AuthStorage.instance.clearTokens();
      for (final pending in _waiting) {
        pending.handler.next(refreshErr);
      }
      _waiting.clear();
      handler.next(err);
    } finally {
      _refreshing = false;
    }
  }
}

class _PendingRetry {
  _PendingRetry(this.options, this.handler);

  final RequestOptions options;
  final ErrorInterceptorHandler handler;
}

/// Riverpod provider for the shared client.
final apiClientProvider = Provider<ApiClient>((ref) => ApiClient.instance);
