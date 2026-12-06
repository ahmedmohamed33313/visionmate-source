import 'dart:typed_data';

import 'package:visionmate_app/core/visionmate_api.dart';
import 'package:visionmate_app/models/models.dart';

/// A stand-in for the Django backend so widget tests never touch the network.
class FakeApi implements VisionMateApi {
  FakeApi({
    this.failWith,
    this.analysis,
    List<AnalysisSummary> history = const [],
  }) : items = history;

  ApiException? failWith;
  Analysis? analysis;
  final List<AnalysisSummary> items;
  UserSettings storedSettings = const UserSettings();
  EmergencyContact storedContact = const EmergencyContact();
  bool sessionValid = true;
  int analyzeCalls = 0;
  int handwritingCalls = 0;
  HandwritingResult? handwritingResult;
  String? lastQuestion;

  User _user = const User(id: 1, email: 'shehab@example.com', fullName: 'شهاب');

  @override
  Future<AuthResult> login(String email, String password) async {
    if (failWith != null) throw failWith!;
    return AuthResult(user: _user, access: 'a', refresh: 'r');
  }

  @override
  Future<AuthResult> register({
    required String email,
    required String password,
    String fullName = '',
    String phone = '',
  }) async {
    _user = User(id: 1, email: email, fullName: fullName);
    return AuthResult(user: _user, access: 'a', refresh: 'r');
  }

  @override
  Future<User> me() async => _user;

  @override
  Future<UserSettings> settings() async => storedSettings;

  @override
  Future<UserSettings> updateSettings(Map<String, dynamic> patch) async {
    storedSettings = UserSettings(
      language: patch['language'] as String? ?? storedSettings.language,
      detailLevel: patch['detail_level'] as String? ?? storedSettings.detailLevel,
      speechRate: (patch['speech_rate'] as num?)?.toDouble() ?? storedSettings.speechRate,
      autoSpeakResults:
          patch['auto_speak_results'] as bool? ?? storedSettings.autoSpeakResults,
      announceScreens: patch['announce_screens'] as bool? ?? storedSettings.announceScreens,
      highContrast: patch['high_contrast'] as bool? ?? storedSettings.highContrast,
      largeText: patch['large_text'] as bool? ?? storedSettings.largeText,
      saveImages: patch['save_images'] as bool? ?? storedSettings.saveImages,
    );
    return storedSettings;
  }

  @override
  Future<EmergencyContact> emergencyContact() async => storedContact;

  @override
  Future<EmergencyContact> updateEmergencyContact(Map<String, dynamic> patch) async {
    storedContact = EmergencyContact(
      name: patch['name'] as String? ?? storedContact.name,
      phone: patch['phone'] as String? ?? storedContact.phone,
      relationship: patch['relationship'] as String? ?? storedContact.relationship,
      notifyOnFailure:
          patch['notify_on_failure'] as bool? ?? storedContact.notifyOnFailure,
    );
    return storedContact;
  }

  LetterResult? letterResult;
  int letterCalls = 0;

  @override
  Future<LetterResult> recognizeLetter(
    Uint8List bytes, {
    required String filename,
    String? language,
  }) async {
    letterCalls += 1;
    if (failWith != null) throw failWith!;
    return letterResult ??
        const LetterResult(letter: 'ب', nameAr: 'باء', nameEn: 'beh', confidence: 0.9);
  }

  @override
  Future<HandwritingResult> handwriting(
    Uint8List bytes, {
    required String filename,
    String? language,
  }) async {
    handwritingCalls += 1;
    if (failWith != null) throw failWith!;
    return handwritingResult ??
        const HandwritingResult(
          text: 'اشتري لبن وخبز',
          lines: ['اشتري لبن وخبز'],
          language: 'ar',
          engine: 'gemini',
          model: 'test-model',
          latencyMs: 1200,
        );
  }

  @override
  Future<Analysis> analyze(
    Uint8List bytes, {
    required String filename,
    String? question,
    String? language,
  }) async {
    analyzeCalls += 1;
    lastQuestion = question;
    if (failWith != null) throw failWith!;
    return analysis ??
        Analysis(
          id: 7,
          status: 'success',
          question: question ?? '',
          language: language ?? 'ar',
          description: 'كرسي خشب على يمينك، والباب قدامك على بعد خطوتين.',
          provider: 'gemini',
          model: 'gemini-2.0-flash',
          latencyMs: 1840,
          hasImage: true,
          createdAt: DateTime(2026, 12, 1, 15, 20),
        );
  }

  @override
  Future<List<AnalysisSummary>> history() async => items;

  @override
  Future<Analysis> historyDetail(int id) async => analysis ??
      Analysis(
        id: id,
        status: 'success',
        description: 'كرسي خشب على يمينك، والباب قدامك على بعد خطوتين.',
        provider: 'gemini',
        model: 'gemini-2.0-flash',
        createdAt: DateTime(2026, 12, 1, 15, 20),
      );

  @override
  Future<void> logout() async {}

  @override
  Future<bool> hasSession() async => sessionValid;

  @override
  Future<ServerHealth> health() async => const ServerHealth(aiConfigured: true, provider: 'gemini', model: 'test');
}
