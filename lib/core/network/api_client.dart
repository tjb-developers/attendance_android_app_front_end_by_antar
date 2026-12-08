import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';

/// Configuration for backend REST API connection.
/// Values can be supplied at build/run time using --dart-define or from .env
class ApiConfig {
  /// Base URL of the backend REST API
  /// e.g. https://attendancetrackerbackend.tripurajalboard.com/api/v1
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://attendancetrackerbackend.tripurajalboard.com/api/v1',
  );

  /// Request timeout in milliseconds (default: 30 seconds)
  static const int timeoutMs = int.fromEnvironment(
    'API_TIMEOUT_MS',
    defaultValue: 30000,
  );

  /// True when a backend API URL has been configured
  static bool get isConfigured =>
      baseUrl.isNotEmpty && baseUrl.startsWith('http');

  static Future<void> initialize() async {
    if (isConfigured) {
      debugPrint('[ApiConfig] REST API initialized with Base URL: $baseUrl');
    } else {
      debugPrint(
        '[ApiConfig] Running in frontend standalone mode. Configure API_BASE_URL to connect to live backend.',
      );
    }
  }
}

/// Robust HTTP REST Client for mobile frontend communication with backend team's API
class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  ApiClient._internal();

  final FlutterSecureStorage _storage = const FlutterSecureStorage();
  final http.Client _httpClient = http.Client();
  String? _cachedToken;
  Future<bool> Function()? _onUnauthorizedRefresh;
  VoidCallback? _onSessionExpired;
  Future<bool>? _refreshFuture;

  void configureAuthHandlers({
    Future<bool> Function()? onUnauthorizedRefresh,
    VoidCallback? onSessionExpired,
  }) {
    _onUnauthorizedRefresh = onUnauthorizedRefresh;
    _onSessionExpired = onSessionExpired;
  }

  Future<bool> tryRefreshToken() async {
    if (_onUnauthorizedRefresh == null) return false;
    if (_refreshFuture != null) return _refreshFuture!;
    _refreshFuture = _onUnauthorizedRefresh!.call().whenComplete(() {
      _refreshFuture = null;
    });
    return _refreshFuture!;
  }

  void notifySessionExpired() => _onSessionExpired?.call();

  bool _isPublicAuthPath(String path) {
    final lower = path.toLowerCase();
    return lower.startsWith('/auth/login') ||
        lower.startsWith('/auth/forgot-password') ||
        lower.startsWith('/auth/verify-otp') ||
        lower.startsWith('/auth/reset-password');
  }

  Future<http.Response> _sendWithAuthRetry(
    String path,
    Future<http.Response> Function(Map<String, String> headers) send,
  ) async {
    final initialToken = await getAuthToken();
    final headers = await _getHeaders();
    var response = await send(headers);
    if (response.statusCode == 401 &&
        !_isPublicAuthPath(path) &&
        initialToken != null &&
        initialToken.isNotEmpty) {
      final refreshed = await tryRefreshToken();
      if (refreshed) {
        final retryHeaders = await _getHeaders();
        response = await send(retryHeaders);
      }
      if (response.statusCode == 401) {
        _onSessionExpired?.call();
      }
    }
    return response;
  }

  /// Retrieve stored JWT / Bearer token
  Future<String?> getAuthToken() async {
    if (_cachedToken != null && _cachedToken!.isNotEmpty) {
      return _cachedToken;
    }
    try {
      final stored = await _storage
          .read(key: AppConstants.keyAuthToken)
          .timeout(const Duration(seconds: 2));
      if (stored != null && stored.isNotEmpty) {
        _cachedToken = stored;
        return stored;
      }
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      final fallback = prefs.getString(AppConstants.keyAuthToken);
      if (fallback != null && fallback.isNotEmpty) {
        _cachedToken = fallback;
        return fallback;
      }
    } catch (_) {}
    return null;
  }

  /// Store Bearer token upon login
  Future<void> saveAuthToken(String token) async {
    _cachedToken = token;
    try {
      await _storage.write(key: AppConstants.keyAuthToken, value: token);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(AppConstants.keyAuthToken, token);
    } catch (_) {}
  }

  /// Clear token on logout
  Future<void> clearAuthToken() async {
    _cachedToken = null;
    try {
      await _storage.delete(key: AppConstants.keyAuthToken);
    } catch (_) {}
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(AppConstants.keyAuthToken);
    } catch (_) {}
  }

  /// Construct standard JSON headers including Authorization Bearer token
  Future<Map<String, String>> _getHeaders({
    Map<String, String>? extraHeaders,
  }) async {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final token = await getAuthToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (extraHeaders != null) {
      headers.addAll(extraHeaders);
    }
    return headers;
  }

  Uri _buildUri(String path, [Map<String, dynamic>? queryParameters]) {
    var base = ApiConfig.baseUrl.endsWith('/')
        ? ApiConfig.baseUrl.substring(0, ApiConfig.baseUrl.length - 1)
        : ApiConfig.baseUrl;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    if (!base.endsWith('/api/v1') && !cleanPath.startsWith('/api/v1')) {
      base = '$base/api/v1';
    }
    final fullUrl = '$base$cleanPath';

    if (queryParameters != null && queryParameters.isNotEmpty) {
      final stringParams = queryParameters.map(
        (k, v) => MapEntry(k, v.toString()),
      );
      return Uri.parse(fullUrl).replace(queryParameters: stringParams);
    }
    return Uri.parse(fullUrl);
  }

  /// Perform GET request
  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    if (!ApiConfig.isConfigured) return null;
    try {
      final uri = _buildUri(path, queryParameters);
      final response = await _sendWithAuthRetry(
        path,
        (headers) => _httpClient
            .get(uri, headers: headers)
            .timeout(Duration(milliseconds: ApiConfig.timeoutMs)),
      );
      return _processResponse(response);
    } on TimeoutException catch (e) {
      debugPrint('[ApiClient] GET $path timeout: $e');
      throw ApiException(
        'Connection timed out. Check that your phone is on the same Wi-Fi as the server.',
        statusCode: 408,
      );
    } catch (e) {
      debugPrint('[ApiClient] GET $path error: $e');
      rethrow;
    }
  }

  Future<Uint8List> getPdf(String location) async {
    final base = _buildUri('/');
    var uri = base.resolve(location);
    for (var hop = 0; hop < 6; hop++) {
      final sameOrigin = uri.isScheme('http') || uri.isScheme('https')
          ? uri.origin == base.origin
          : false;
      if (!uri.isScheme('https') && !(sameOrigin && uri.isScheme('http'))) {
        throw const FormatException('Unsupported document URL');
      }
      final request = http.Request('GET', uri)..followRedirects = false;
      request.headers['Accept'] = 'application/pdf';
      if (sameOrigin) {
        final token = await getAuthToken();
        if (token != null && token.isNotEmpty)
          request.headers['Authorization'] = 'Bearer $token';
      }
      final timeout = Duration(milliseconds: ApiConfig.timeoutMs);
      final response = await _httpClient.send(request).timeout(timeout);
      final redirect = response.headers['location'];
      if (response.statusCode >= 300 &&
          response.statusCode < 400 &&
          redirect != null) {
        await response.stream.drain<void>().timeout(timeout);
        uri = uri.resolve(redirect);
        continue;
      }
      if (response.statusCode != 200) {
        await response.stream.drain<void>().timeout(timeout);
        throw ApiException(
          'Could not load the attachment',
          statusCode: response.statusCode,
        );
      }
      final bytes = await response.stream.toBytes().timeout(timeout);
      if (!latin1.decode(bytes.take(1024).toList()).contains('%PDF-'))
        throw const FormatException('Invalid PDF');
      return bytes;
    }
    throw const FormatException('Too many document redirects');
  }

  /// Perform POST request
  Future<dynamic> post(String path, {dynamic body}) async {
    if (!ApiConfig.isConfigured) return null;
    try {
      final uri = _buildUri(path);
      final encodedBody = body != null ? jsonEncode(body) : null;
      final response = await _sendWithAuthRetry(
        path,
        (headers) => _httpClient
            .post(uri, headers: headers, body: encodedBody)
            .timeout(Duration(milliseconds: ApiConfig.timeoutMs)),
      );
      return _processResponse(response);
    } on TimeoutException catch (e) {
      debugPrint('[ApiClient] POST $path timeout: $e');
      throw ApiException(
        'Connection timed out. Check that your phone is on the same Wi-Fi as the server.',
        statusCode: 408,
      );
    } catch (e) {
      debugPrint('[ApiClient] POST $path error: $e');
      rethrow;
    }
  }

  /// Perform PUT request
  Future<dynamic> put(String path, {dynamic body}) async {
    if (!ApiConfig.isConfigured) return null;
    try {
      final uri = _buildUri(path);
      final encodedBody = body != null ? jsonEncode(body) : null;
      final response = await _sendWithAuthRetry(
        path,
        (headers) => _httpClient
            .put(uri, headers: headers, body: encodedBody)
            .timeout(Duration(milliseconds: ApiConfig.timeoutMs)),
      );
      return _processResponse(response);
    } on TimeoutException catch (e) {
      debugPrint('[ApiClient] PUT $path timeout: $e');
      throw ApiException(
        'Connection timed out. Check that your phone is on the same Wi-Fi as the server.',
        statusCode: 408,
      );
    } catch (e) {
      debugPrint('[ApiClient] PUT $path error: $e');
      rethrow;
    }
  }

  /// Perform multipart/form-data PUT request (e.g. profile photo upload)
  Future<dynamic> putMultipart(
    String path, {
    required String fileField,
    required Uint8List fileBytes,
    required String filename,
    MediaType? contentType,
    Map<String, String>? fields,
  }) async {
    if (!ApiConfig.isConfigured) return null;
    try {
      final uri = _buildUri(path);
      Future<http.Response> sendMultipart(Map<String, String> headers) async {
        final req = http.MultipartRequest('PUT', uri);
        final token = headers['Authorization'];
        if (token != null && token.isNotEmpty) {
          req.headers['Authorization'] = token;
        }
        req.headers['Accept'] = 'application/json';
        if (fields != null && fields.isNotEmpty) {
          req.fields.addAll(fields);
        }
        req.files.add(
          http.MultipartFile.fromBytes(
            fileField,
            fileBytes,
            filename: filename,
            contentType: contentType,
          ),
        );
        final streamed = await _httpClient
            .send(req)
            .timeout(Duration(milliseconds: ApiConfig.timeoutMs));
        return http.Response.fromStream(streamed);
      }

      final response = await _sendWithAuthRetry(path, sendMultipart);
      return _processResponse(response);
    } on TimeoutException catch (e) {
      debugPrint('[ApiClient] PUT multipart $path timeout: $e');
      throw ApiException(
        'Connection timed out. Check that your phone is on the same Wi-Fi as the server.',
        statusCode: 408,
      );
    } catch (e) {
      debugPrint('[ApiClient] PUT multipart $path error: $e');
      rethrow;
    }
  }

  /// Perform PATCH request
  Future<dynamic> patch(String path, {dynamic body}) async {
    if (!ApiConfig.isConfigured) return null;
    try {
      final uri = _buildUri(path);
      final encodedBody = body != null ? jsonEncode(body) : null;
      final response = await _sendWithAuthRetry(
        path,
        (headers) => _httpClient
            .patch(uri, headers: headers, body: encodedBody)
            .timeout(Duration(milliseconds: ApiConfig.timeoutMs)),
      );
      return _processResponse(response);
    } on TimeoutException catch (e) {
      debugPrint('[ApiClient] PATCH $path timeout: $e');
      throw ApiException(
        'Connection timed out. Check that your phone is on the same Wi-Fi as the server.',
        statusCode: 408,
      );
    } catch (e) {
      debugPrint('[ApiClient] PATCH $path error: $e');
      rethrow;
    }
  }

  /// Perform DELETE request
  Future<dynamic> delete(String path) async {
    if (!ApiConfig.isConfigured) return null;
    try {
      final uri = _buildUri(path);
      final response = await _sendWithAuthRetry(
        path,
        (headers) => _httpClient
            .delete(uri, headers: headers)
            .timeout(Duration(milliseconds: ApiConfig.timeoutMs)),
      );
      return _processResponse(response);
    } catch (e) {
      debugPrint('[ApiClient] DELETE $path error: $e');
      rethrow;
    }
  }

  dynamic _processResponse(http.Response response) {
    final statusCode = response.statusCode;
    final bodyString = response.body;
    dynamic jsonBody;
    try {
      jsonBody = jsonDecode(bodyString);
    } catch (_) {
      jsonBody = bodyString;
    }

    if (statusCode >= 200 && statusCode < 300) {
      return jsonBody;
    } else {
      String message = switch (statusCode) {
        401 => 'Invalid email or password',
        403 => 'Account is inactive or not provisioned',
        400 => 'Invalid request parameters',
        _ => 'Request failed ($statusCode)',
      };
      if (jsonBody is Map) {
        if (jsonBody['message'] != null &&
            jsonBody['message'].toString().trim().isNotEmpty) {
          message = jsonBody['message'].toString();
        } else if (jsonBody['error'] != null &&
            jsonBody['error'].toString().trim().isNotEmpty) {
          message = jsonBody['error'].toString();
        } else if (jsonBody['detail'] != null &&
            jsonBody['detail'].toString().trim().isNotEmpty) {
          message = jsonBody['detail'].toString();
        }
      }
      throw ApiException(message, statusCode: statusCode, response: jsonBody);
    }
  }
}

class ApiException implements Exception {
  final String message;
  final int statusCode;
  final dynamic response;

  ApiException(this.message, {this.statusCode = 500, this.response});

  @override
  String toString() => message;
}
