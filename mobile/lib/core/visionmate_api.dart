import 'dart:typed_data';

import '../models/models.dart';

/// Everything the app needs from the backend, in one interface.
/// `HttpVisionMateApi` talks to Django; tests use a fake.
abstract class VisionMateApi {
  Future<AuthResult> login(String email, String password);

  Future<AuthResult> register({
    required String email,
    required String password,
    String fullName,
    String phone,
  });

  Future<User> me();

  Future<UserSettings> settings();

  Future<UserSettings> updateSettings(Map<String, dynamic> patch);

  Future<EmergencyContact> emergencyContact();

  Future<EmergencyContact> updateEmergencyContact(Map<String, dynamic> patch);

  Future<Analysis> analyze(
    Uint8List bytes, {
    required String filename,
    String? question,
    String? language,
  });

  /// Reads handwriting (the separate handwriting button), not a scene.
  Future<HandwritingResult> handwriting(
    Uint8List bytes, {
    required String filename,
    String? language,
  });

  /// Reads ONE handwritten letter with the small on-server CNN.
  Future<LetterResult> recognizeLetter(
    Uint8List bytes, {
    required String filename,
    String? language,
  });

  Future<List<AnalysisSummary>> history();

  Future<Analysis> historyDetail(int id);

  Future<void> logout();

  Future<bool> hasSession();

  /// Server reachability and whether an AI provider is configured.
  Future<ServerHealth> health();
}
