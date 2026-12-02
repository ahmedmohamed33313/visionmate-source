import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Access and refresh tokens, kept in the platform keystore.
abstract class TokenStore {
  Future<void> save(String access, String refresh);
  Future<void> clear();
  Future<String?> get access;
  Future<String?> get refresh;
}

class SecureTokenStore implements TokenStore {
  static const _accessKey = 'visionmate.access';
  static const _refreshKey = 'visionmate.refresh';

  final FlutterSecureStorage _storage;

  SecureTokenStore([FlutterSecureStorage? storage])
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  @override
  Future<void> save(String access, String refresh) async {
    await _storage.write(key: _accessKey, value: access);
    await _storage.write(key: _refreshKey, value: refresh);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }

  @override
  Future<String?> get access => _storage.read(key: _accessKey);

  @override
  Future<String?> get refresh => _storage.read(key: _refreshKey);
}

/// In-memory store for tests and for platforms without a keystore.
class MemoryTokenStore implements TokenStore {
  String? _access;
  String? _refresh;

  @override
  Future<void> save(String access, String refresh) async {
    _access = access;
    _refresh = refresh;
  }

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }

  @override
  Future<String?> get access async => _access;

  @override
  Future<String?> get refresh async => _refresh;

  String get debugDump => jsonEncode({'access': _access, 'refresh': _refresh});
}
