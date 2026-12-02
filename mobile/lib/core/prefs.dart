import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Small on-device preferences: backend address and UI language before sign-in.
class Prefs {
  static const _server = 'visionmate.server';
  static const _serverBuild = 'visionmate.server.build';
  static const _lang = 'visionmate.lang';
  static const _theme = 'visionmate.theme';
  static const FlutterSecureStorage _s =
      FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true));

  /// The address the user typed in the server dialog, but only if it was saved
  /// by a build with the same built-in address. An override left over from an
  /// older install (for example a localhost address) is ignored, so updating
  /// the app can never leave it pointing at a dead server.
  static Future<String?> server({required String builtIn}) async {
    try {
      final built = await _s.read(key: _serverBuild);
      if (built != builtIn) return null;
      return await _s.read(key: _server);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setServer(String v, {required String builtIn}) async {
    try {
      await _s.write(key: _serverBuild, value: builtIn);
      await _s.write(key: _server, value: v);
    } catch (_) {}
  }

  static Future<String?> lang() async {
    try {
      return await _s.read(key: _lang);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setLang(String v) async {
    try {
      await _s.write(key: _lang, value: v);
    } catch (_) {}
  }

  static Future<String?> theme() async {
    try {
      return await _s.read(key: _theme);
    } catch (_) {
      return null;
    }
  }

  static Future<void> setTheme(String v) async {
    try {
      await _s.write(key: _theme, value: v);
    } catch (_) {}
  }

  /// Accepts "192.168.1.5:8000" or a full URL; returns a clean base URL.
  static String normalize(String input) {
    var v = input.trim();
    if (v.isEmpty) return v;
    if (!v.startsWith('http://') && !v.startsWith('https://')) v = 'http://$v';
    while (v.endsWith('/')) {
      v = v.substring(0, v.length - 1);
    }
    return v;
  }
}
