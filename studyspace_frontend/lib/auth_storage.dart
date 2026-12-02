import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'models.dart';

class AuthStorage {
  static const _sessionKey = 'studyspace_secure_session_v2';
  static const _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  // Memória volátil para Web evita gravar token em localStorage acessível pelo console
  static String? _webMemorySession;

  Future<void> saveSession(AuthSession session) async {
    final raw = jsonEncode(session.toJson());
    if (kIsWeb) {
      _webMemorySession = raw;
      return;
    }
    try {
      await _secureStorage.write(key: _sessionKey, value: raw);
    } catch (_) {
      // Falha silenciosa caso o Keystore do dispositivo esteja indisponível
    }
  }

  Future<AuthSession?> readSession() async {
    String? raw;
    if (kIsWeb) {
      raw = _webMemorySession;
    } else {
      try {
        raw = await _secureStorage.read(key: _sessionKey);
      } catch (_) {
        await clearSession();
        return null;
      }
    }

    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final session = AuthSession.fromJson(map);
      if (session.accessToken.isEmpty || session.user.id.isEmpty) {
        return null;
      }
      return session;
    } catch (_) {
      await clearSession();
      return null;
    }
  }

  Future<void> clearSession() async {
    _webMemorySession = null;
    if (!kIsWeb) {
      try {
        await _secureStorage.delete(key: _sessionKey);
      } catch (_) {}
    }
  }
}