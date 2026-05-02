import 'dart:convert';
import 'dart:io' show Platform;
import 'package:http/http.dart' as http;
import 'package:findmed_mobile/services/app_config.dart';

class Api {
  // Picks an appropriate base URL depending on the platform:
  // - Android emulator: 10.0.2.2 -> host machine
  // - iOS simulator / desktop: localhost or 127.0.0.1
  static String get BASE {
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
    if (Platform.isAndroid) return 'https://findmed-backend-1.onrender.com/api';
    if (Platform.isIOS) return 'https://findmed-backend-1.onrender.com/api';
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      return 'https://findmed-backend-1.onrender.com/api';
    }
    return 'https://findmed-backend-1.onrender.com/api';
  }

  static Future<Map<String, dynamic>> post(String path, Map body,
      {Map<String, String>? headers}) async {
    final uri = Uri.parse('$BASE$path');
    final res = await http.post(uri,
        body: jsonEncode(body),
        headers: {'Content-Type': 'application/json', ...?headers});
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body) as Map<String, dynamic>;
    }
    // Try to extract a helpful message from the response body
    try {
      final m = jsonDecode(res.body);
      if (m is Map && m['message'] != null) {
        throw Exception('${m['message']}');
      }
    } catch (_) {}
    // Fallback to raw body or status
    final respBody = res.body.isNotEmpty ? res.body : 'HTTP ${res.statusCode}';
    throw Exception(respBody);
  }

  static Future<dynamic> get(String path,
      {Map<String, String>? params, Map<String, String>? headers}) async {
    var uri = Uri.parse('$BASE$path');
    if (params != null && params.isNotEmpty) {
      uri = uri.replace(queryParameters: params);
    }
    final res = await http.get(uri, headers: {...?headers});
    if (res.statusCode >= 200 && res.statusCode < 300) {
      return jsonDecode(res.body);
    }
    try {
      final m = jsonDecode(res.body);
      if (m is Map && m['message'] != null) throw Exception('${m['message']}');
    } catch (_) {}
    final respBody = res.body.isNotEmpty ? res.body : 'HTTP ${res.statusCode}';
    throw Exception(respBody);
  }

  static Future<Map<String, dynamic>> delete(String path,
      {Map<String, String>? headers}) async {
    final uri = Uri.parse('$BASE$path');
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
    final uri = Uri.parse('$BASE$path');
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
