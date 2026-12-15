import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import 'account_gate.dart';

// The error thrown when a request fails. Show [message] to the user.
class ApiException implements Exception {
  final String message;
  final int statusCode; // HTTP status (0 = could not reach the server)
  final String? errorCode; // e.g. "email_taken", "insufficient_flowers"

  // True when the login session ended and the user is already being sent to
  // the login page. Screens can ignore this error.
  final bool sessionExpired;

  ApiException(this.message,
      {this.statusCode = 0, this.errorCode, this.sessionExpired = false});

  @override
  String toString() => message;
}

// All HTTP communication with the backend goes through this class.
class ApiService {
  // The ONLY place where the backend address is written.
  // TODO: replace with the real domain when it is supplied.
  static const String baseUrl = 'https://drezolive.onrender.com/api/v1';

  // Lets the service move to the login page from anywhere (set in main.dart).
  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();

  static bool _isLoggingOut = false;
  static Future<bool>? _refreshing;

  // Called when the session can no longer be renewed (expired token).
  // Clears the tokens and opens the login page. No error is shown.
  static Future<void> forceLogout() async {
    if (_isLoggingOut) return;
    // A suspended account already got its own page; keep the tokens so the
    // page can notice when an admin restores the account.
    if (AccountGate.suspendedPageOpen) return;
    _isLoggingOut = true;
    try {
      await clearTokens();
      final nav = navigatorKey.currentState;
      if (nav != null) {
        nav.pushNamedAndRemoveUntil('/login', (route) => false);
      }
    } finally {
      // Allow a future session to be ended again after a short pause.
      Future.delayed(const Duration(seconds: 2), () => _isLoggingOut = false);
    }
  }

  // Asks the server for a new access token with the refresh token.
  // Several requests failing together share one refresh call.
  static Future<bool> _tryRefresh() {
    return _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);
  }

  static Future<bool> _doRefresh() async {
    try {
      final refresh = await getRefreshToken();
      if (refresh == null) return false;
      final response = await http
          .post(
            Uri.parse('$baseUrl/auth/refresh'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
              'Authorization': 'Bearer $refresh',
            },
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        _checkSuspended(response.body);
        return false;
      }
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final newToken = json['data']?['access_token'];
      if (newToken is! String) return false;
      await saveAccessToken(newToken);
      return true;
    } catch (_) {
      return false;
    }
  }

  // A suspended account gets 403 "account_suspended" from every request.
  // The phone remembers it and opens the suspension page.
  static void _checkSuspended(String body) {
    try {
      final json = jsonDecode(body);
      if (json is! Map || json['error_code'] != 'account_suspended') return;
      final reason = json['reason'];
      AccountGate.markSuspended(reason is String ? reason : null);
      final nav = navigatorKey.currentState;
      if (nav != null && !AccountGate.suspendedPageOpen) {
        AccountGate.suspendedPageOpen = true;
        nav.pushNamedAndRemoveUntil('/suspended', (route) => false);
      }
    } catch (_) {}
  }

  static ApiException _sessionEnded() {
    forceLogout();
    return ApiException('Session expired.',
        statusCode: 401, errorCode: 'session_expired', sessionExpired: true);
  }

  // Makes sure the stored access token still works (renews it if needed).
  // Used before opening socket connections, which cannot renew by themselves.
  static Future<void> ensureSession() async {
    await get('/users/me');
  }

  // True when the access token has expired or will within [margin].
  // An unreadable token counts as expired so it gets renewed.
  static bool _tokenExpiresWithin(String token, Duration margin) {
    try {
      final parts = token.split('.');
      if (parts.length != 3) return true;
      final payload = utf8.decode(base64Url.decode(base64Url.normalize(parts[1])));
      final exp = (jsonDecode(payload) as Map<String, dynamic>)['exp'];
      if (exp is! num) return true;
      final expiry =
          DateTime.fromMillisecondsSinceEpoch((exp * 1000).toInt(), isUtc: true);
      return DateTime.now().toUtc().add(margin).isAfter(expiry);
    } catch (_) {
      return true;
    }
  }

  // Returns an access token that is good for at least the next minute,
  // renewing it first if needed. Sockets call this every time they connect or
  // reconnect, so they never send an old token.
  static Future<String?> getFreshAccessToken() async {
    var token = await getAccessToken();
    if (token == null || _tokenExpiresWithin(token, const Duration(seconds: 60))) {
      await _tryRefresh();
      token = await getAccessToken();
    }
    return token;
  }

  // ---------- Token storage (encrypted by the phone's secure storage) ----------

  static const FlutterSecureStorage _storage = FlutterSecureStorage();
  static const String _accessKey = 'access_token';
  static const String _refreshKey = 'refresh_token';

  static Future<void> saveTokens(String accessToken, String refreshToken) async {
    await _storage.write(key: _accessKey, value: accessToken);
    await _storage.write(key: _refreshKey, value: refreshToken);
  }

  static Future<void> saveAccessToken(String accessToken) async {
    await _storage.write(key: _accessKey, value: accessToken);
  }

  static Future<String?> getAccessToken() {
    return _storage.read(key: _accessKey);
  }

  static Future<String?> getRefreshToken() {
    return _storage.read(key: _refreshKey);
  }

  static Future<void> clearTokens() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }

  // ---------- Requests ----------
  // Each function returns the full decoded response:
  // { "success": true, "message": "...", "data": {...} }
  // Set requiresAuth to false for public endpoints (login, register...).
  // Set useRefreshToken to true only for POST /auth/refresh.

  static Future<Map<String, dynamic>> get(
    String path, {
    Map<String, String>? query,
    bool requiresAuth = true,
  }) {
    return _send('GET', path, query: query, requiresAuth: requiresAuth);
  }

  static Future<Map<String, dynamic>> post(
    String path, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
    bool useRefreshToken = false,
  }) {
    return _send('POST', path,
        body: body,
        requiresAuth: requiresAuth,
        useRefreshToken: useRefreshToken);
  }

  static Future<Map<String, dynamic>> put(
    String path, {
    Map<String, dynamic>? body,
    bool requiresAuth = true,
  }) {
    return _send('PUT', path, body: body, requiresAuth: requiresAuth);
  }

  static Future<Map<String, dynamic>> delete(
    String path, {
    bool requiresAuth = true,
  }) {
    return _send('DELETE', path, requiresAuth: requiresAuth);
  }

  // Uploads one file as multipart/form-data (e.g. the profile picture).
  static Future<Map<String, dynamic>> uploadFile(
    String path, {
    required String field,
    required String filePath,
    bool retried = false,
  }) async {
    final token = await getAccessToken();
    if (token == null) throw _sessionEnded();

    final request = http.MultipartRequest('POST', Uri.parse('$baseUrl$path'));
    request.headers['Authorization'] = 'Bearer $token';
    request.headers['Accept'] = 'application/json';
    request.files.add(await http.MultipartFile.fromPath(field, filePath));

    http.Response response;
    try {
      final streamed = await request.send().timeout(const Duration(seconds: 60));
      response = await http.Response.fromStream(streamed);
    } catch (e) {
      throw ApiException('Could not reach the server. Check your internet connection.');
    }

    if (response.statusCode == 401) {
      if (!retried && await _tryRefresh()) {
        return uploadFile(path,
            field: field, filePath: filePath, retried: true);
      }
      throw _sessionEnded();
    }

    if (response.statusCode == 403) _checkSuspended(response.body);
    Map<String, dynamic> json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      throw ApiException('The server sent an unexpected response.',
          statusCode: response.statusCode);
    }
    final isOk = response.statusCode >= 200 && response.statusCode < 300;
    if (!isOk || json['success'] == false) {
      throw ApiException(
        safeMessage(json['message'], response.statusCode),
        statusCode: response.statusCode,
        errorCode: json['error_code'],
      );
    }
    return json;
  }

  // ---------- Shared code for all requests ----------

  static Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
    bool requiresAuth = true,
    bool useRefreshToken = false,
    bool retried = false,
  }) async {
    // 1. Build the full URL from the central base URL.
    Uri url = Uri.parse('$baseUrl$path');
    if (query != null && query.isNotEmpty) {
      url = url.replace(queryParameters: query);
    }

    // 2. Build the headers.
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (requiresAuth) {
      String? token;
      if (useRefreshToken) {
        token = await getRefreshToken();
      } else {
        token = await getAccessToken();
      }
      if (token == null) {
        throw _sessionEnded();
      }
      headers['Authorization'] = 'Bearer $token';
    }

    // 3. Send the request.
    final request = http.Request(method, url);
    request.headers.addAll(headers);
    if (body != null) {
      request.body = jsonEncode(body);
    }

    http.Response response;
    try {
      final streamed = await request.send().timeout(const Duration(seconds: 30));
      response = await http.Response.fromStream(streamed);
    } catch (e) {
      throw ApiException('Could not reach the server. Check your internet connection.');
    }

    // 4. An expired or invalid token is not an error for the user: renew it
    // once, and if that is not possible send the user to the login page.
    if (response.statusCode == 401 && requiresAuth) {
      if (useRefreshToken) throw _sessionEnded();
      if (!retried && await _tryRefresh()) {
        return _send(method, path,
            body: body, query: query, requiresAuth: requiresAuth, retried: true);
      }
      throw _sessionEnded();
    }

    // 5. Decode the JSON answer.
    if (response.statusCode == 403) _checkSuspended(response.body);
    Map<String, dynamic> json;
    try {
      json = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (e) {
      throw ApiException('The server sent an unexpected response.',
          statusCode: response.statusCode);
    }

    // 6. Turn failures into an ApiException.
    final isOk = response.statusCode >= 200 && response.statusCode < 300;
    if (!isOk || json['success'] == false) {
      throw ApiException(
        safeMessage(json['message'], response.statusCode),
        statusCode: response.statusCode,
        errorCode: json['error_code'],
      );
    }

    return json;
  }

  // Words that mean a message is technical and must never reach the user.
  static final RegExp _technical = RegExp(
      r'(exception|traceback|stack|sql|psycopg|sqlalchemy|videosdk|token_|'
      r'socket|errno|timeout|internal server|\bhttp\b|\bapi\b|null|'
      r'database|constraint|0x[0-9a-f]+|\.py|\.dart)',
      caseSensitive: false);

  // Returns text that is safe to show. Server errors (5xx), unreadable and
  // technical messages become a friendly generic sentence.
  static String safeMessage(dynamic raw, int statusCode) {
    final text = raw is String ? raw.trim() : '';
    if (text.isEmpty ||
        statusCode >= 500 ||
        text.length > 160 ||
        _technical.hasMatch(text)) {
      return statusCode >= 500 || text.isEmpty
          ? _defaultMessage(statusCode)
          : 'Something went wrong. Please try again.';
    }
    return text;
  }

  // Used only when the server did not send its own message.
  static String _defaultMessage(int statusCode) {
    switch (statusCode) {
      case 400:
        return 'Invalid input.';
      case 401:
        return 'Please log in again.';
      case 402:
        return 'Not enough balance, or the payment was not completed.';
      case 403:
        return 'You are not allowed to do this.';
      case 404:
        return 'Not found.';
      case 409:
        return 'This conflicts with existing data.';
      case 502:
      case 503:
      case 504:
        return 'Something went wrong. Please try again in a moment.';
      default:
        return 'Something went wrong.';
    }
  }
}
