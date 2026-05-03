import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:findmed_mobile/services/app_config.dart';
import '../widgets/error_boundary.dart';

class Api {
  // Picks an appropriate base URL depending on the platform:
  // - Android emulator: 10.0.2.2 -> host machine
  // - iOS simulator / desktop: localhost or 127.0.0.1
  static String get baseUrl {
    // Read an optionally preconfigured host (host or full URL) from AppConfig.
    final configured = AppConfig.instance.host.value;
    if (configured != null && configured.isNotEmpty) {
      if (configured.startsWith('http://') ||
          configured.startsWith('https://')) {
        return configured.endsWith('/')
            ? '${configured}api'
            : '$configured/api';
      }
      return 'http://$configured/api';
    }

    // No configured host: fall back to sensible platform defaults.
    if (Platform.isAndroid) return 'https://backend-6tzt.onrender.com/api';
    if (Platform.isIOS) return 'https://backend-6tzt.onrender.com/api';
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return 'https://backend-6tzt.onrender.com/api';
    }
    return 'https://backend-6tzt.onrender.com/api';
  }

  static Future<Map<String, dynamic>> post(String path, Map body,
      {Map<String, String>? headers}) async {
    try {
      final uri = Uri.parse('$baseUrl$path');
      debugPrint('API POST: $uri');
      debugPrint('Body: ${jsonEncode(body)}');
      
      final res = await http.post(uri,
          body: jsonEncode(body),
          headers: {'Content-Type': 'application/json', ...?headers});
      
      debugPrint('Response status: ${res.statusCode}');
      debugPrint('Response body: ${res.body}');
      
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return jsonDecode(res.body) as Map<String, dynamic>;
      }
      
      // Handle different error status codes
      String errorMessage;
      switch (res.statusCode) {
        case 400:
          errorMessage = 'Bad request: Please check your input data.';
          break;
        case 401:
          errorMessage = 'Unauthorized: Please log in again.';
          break;
        case 403:
          errorMessage = 'Forbidden: You don\'t have permission to perform this action.';
          break;
        case 404:
          errorMessage = 'Not found: The requested resource was not found.';
          break;
        case 500:
          errorMessage = 'Server error: The server encountered an unexpected error.';
          break;
        case 502:
          errorMessage = 'Server error: The server is temporarily unavailable.';
          break;
        case 503:
          errorMessage = 'Service unavailable: The server is currently down for maintenance.';
          break;
        default:
          errorMessage = 'HTTP ${res.statusCode}: An error occurred.';
      }
      
      // Try to extract a helpful message from the response body
      try {
        final m = jsonDecode(res.body);
        if (m is Map && m['message'] != null) {
          errorMessage = '${m['message']}';
        }
      } catch (_) {}
      
      // Log error for debugging
      ApiErrorHandler.handleError(Exception(errorMessage), StackTrace.current);
      throw Exception(errorMessage);
    } catch (e) {
      if (e is Exception) rethrow;
      ApiErrorHandler.handleError(e, StackTrace.current);
      throw Exception('Network error: Unable to connect to the server.');
    }
  }

  static Future<dynamic> get(String path,
      {Map<String, String>? params, Map<String, String>? headers}) async {
    try {
      var uri = Uri.parse('$baseUrl$path');
      if (params != null && params.isNotEmpty) {
        uri = uri.replace(queryParameters: params);
      }
      debugPrint('API GET: $uri');
      
      final res = await http.get(uri, headers: {...?headers});
      debugPrint('Response status: ${res.statusCode}');
      debugPrint('Response body: ${res.body}');
      
      if (res.statusCode >= 200 && res.statusCode < 300) {
        return jsonDecode(res.body);
      }
      
      // Handle different error status codes
      String errorMessage;
      switch (res.statusCode) {
        case 400:
          errorMessage = 'Bad request: Please check your input data.';
          break;
        case 401:
          errorMessage = 'Unauthorized: Please log in again.';
          break;
        case 403:
          errorMessage = 'Forbidden: You don\'t have permission to access this resource.';
          break;
        case 404:
          errorMessage = 'Not found: The requested resource was not found.';
          break;
        case 500:
          errorMessage = 'Server error: The server encountered an unexpected error.';
          break;
        case 502:
          errorMessage = 'Server error: The server is temporarily unavailable.';
          break;
        case 503:
          errorMessage = 'Service unavailable: The server is currently down for maintenance.';
          break;
        default:
          errorMessage = 'HTTP ${res.statusCode}: An error occurred.';
      }
      
      // Try to extract a helpful message from the response body
      try {
        final m = jsonDecode(res.body);
        if (m is Map && m['message'] != null) {
          errorMessage = '${m['message']}';
        }
      } catch (_) {}
      
      // Log error for debugging
      ApiErrorHandler.handleError(Exception(errorMessage), StackTrace.current);
      throw Exception(errorMessage);
    } catch (e) {
      if (e is Exception) rethrow;
      ApiErrorHandler.handleError(e, StackTrace.current);
      throw Exception('Network error: Unable to connect to the server.');
    }
  }

  static Future<Map<String, dynamic>> delete(String path,
      {Map<String, String>? headers}) async {
    final uri = Uri.parse('$baseUrl$path');
    final res = await http.delete(uri, headers: {...?headers});
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    try {
      final m = jsonDecode(res.body);
      if (m is Map && m['message'] != null) throw Exception('${m['message']}');
    } catch (_) {}
    final respBody = res.body.isNotEmpty ? res.body : 'HTTP ${res.statusCode}';
    throw Exception(respBody);
  }

  static Future<Map<String, dynamic>> put(String path, Map body,
      {Map<String, String>? headers}) async {
    final uri = Uri.parse('$baseUrl$path');
    final res = await http.put(uri,
        body: jsonEncode(body),
        headers: {'Content-Type': 'application/json', ...?headers});
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    try {
      final m = jsonDecode(res.body);
      if (m is Map && m['message'] != null) {
        throw Exception('${m['message']}');
      }
    } catch (_) {}
    final respBody = res.body.isNotEmpty ? res.body : 'HTTP ${res.statusCode}';
    throw Exception(respBody);
  }
}
