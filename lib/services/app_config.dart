import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Simple application configuration persisted locally.
class AppConfig {
  AppConfig._internal();
  static final AppConfig instance = AppConfig._internal();

  static const _kHostKey = 'api_host';

  final ValueNotifier<String?> host = ValueNotifier<String?>(null);

  Future<void> init() async {
    final sp = await SharedPreferences.getInstance();
    host.value = sp.getString(_kHostKey);
  }

  Future<void> setHost(String? h) async {
    final sp = await SharedPreferences.getInstance();
    if (h == null || h.isEmpty) {
      await sp.remove(_kHostKey);
      host.value = null;
    } else {
      await sp.setString(_kHostKey, h);
      host.value = h;
    }
  }
}
