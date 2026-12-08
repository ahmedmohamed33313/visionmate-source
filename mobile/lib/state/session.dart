import 'package:flutter/foundation.dart';

import '../core/visionmate_api.dart';
import '../core/http_api.dart';
import '../core/api_config.dart';
import '../core/prefs.dart';
import '../models/models.dart';
import '../services/speech.dart';

enum SessionStatus { unknown, signedOut, signedIn }

/// Everything the screens share: who is signed in, their settings, the last
/// description, and the busy/error state of the current request.
class Session extends ChangeNotifier {
  Session({required this.api, required this.speech});

  final VisionMateApi api;
  final Speech speech;

  SessionStatus status = SessionStatus.unknown;
  User? user;
  UserSettings settings = const UserSettings();
  EmergencyContact contact = const EmergencyContact();
  Analysis? lastAnalysis;
  String? lastDescription;
  bool busy = false;
  ApiException? error;

  /// 'dark' or 'light'. The high-contrast setting overrides both.
  String themeName = 'dark';

  /// null while the first check runs.
  ServerHealth? health;
  ApiException? healthError;
  bool healthChecking = false;

  String get language => settings.language;
  bool get isSignedIn => status == SessionStatus.signedIn;

  Future<void> setUiLanguage(String lang) async {
    settings = settings.copyWith(language: lang);
    await Prefs.setLang(lang);
    await speech.setLanguage(lang);
    notifyListeners();
  }

  Future<void> setThemeName(String name) async {
    themeName = name == 'light' ? 'light' : 'dark';
    await Prefs.setTheme(themeName);
    notifyListeners();
  }

  /// Asks the server what it can do right now. Used by the home status tiles.
  Future<void> refreshHealth() async {
    if (healthChecking) return;
    healthChecking = true;
    notifyListeners();
    try {
      health = await api.health();
      healthError = null;
    } on ApiException catch (e) {
      health = null;
      healthError = e;
    } catch (_) {
      health = null;
      healthError = const ApiException('unknown', 'Unknown error.', retryable: true);
    }
    healthChecking = false;
    notifyListeners();
  }

  String get serverUrl => (api is HttpVisionMateApi) ? (api as HttpVisionMateApi).baseUrl : '';

  Future<void> setServerUrl(String raw) async {
    final url = Prefs.normalize(raw);
    if (url.isEmpty || api is! HttpVisionMateApi) return;
    (api as HttpVisionMateApi).baseUrl = url;
    await Prefs.setServer(url, builtIn: ApiConfig.baseUrl);
    notifyListeners();
  }

  Future<void> bootstrap() async {
    try {
      if (await api.hasSession()) {
        user = await api.me();
        settings = await api.settings();
        await _applySpeech();
        status = SessionStatus.signedIn;
      } else {
        status = SessionStatus.signedOut;
      }
    } on ApiException catch (e) {
      // Only a rejected token ends the session. If the server is just
      // unreachable at launch, keep the saved login so it is not lost.
      final rejected = e.code == 'not_authenticated' || e.code == 'invalid_token';
      // hasSession only reaches the network when a token is stored.
      status = rejected ? SessionStatus.signedOut : SessionStatus.signedIn;
    }
    notifyListeners();
  }

  Future<void> _applySpeech() async {
    await speech.setRate(settings.speechRate);
    await speech.setLanguage(settings.language);
    speech.enabled = settings.autoSpeakResults;
  }

  Future<bool> signIn(String email, String password) async {
    return _run(() async {
      final result = await api.login(email, password);
      user = result.user;
      final ui = settings.language;
      // Tokens are already saved here, so a failing settings fetch must not
      // turn a successful login into an error.
      try {
        settings = await api.settings();
        if (ui != settings.language) {
          settings = await api.updateSettings({'language': ui});
        }
      } catch (_) {}
      await _applySpeech();
      status = SessionStatus.signedIn;
    });
  }

  Future<bool> signUp({
    required String email,
    required String password,
    String fullName = '',
  }) async {
    return _run(() async {
      final result = await api.register(email: email, password: password, fullName: fullName);
      user = result.user;
      settings = await api.settings();
      await _applySpeech();
      status = SessionStatus.signedIn;
    });
  }

  Future<void> signOut() async {
    await api.logout();
    user = null;
    lastAnalysis = null;
    lastDescription = null;
    health = null;
    status = SessionStatus.signedOut;
    notifyListeners();
  }

  Future<Analysis?> analyze(Uint8List bytes, {String filename = 'capture.jpg', String? question}) async {
    Analysis? result;
    final ok = await _run(() async {
      result = await api.analyze(
        bytes,
        filename: filename,
        question: question,
        language: settings.language,
      );
      lastAnalysis = result;
      lastDescription = result!.description;
    });
    if (ok && result != null && settings.autoSpeakResults) {
      await speech.speak(result!.description, urgent: true, natural: true);
    }
    return result;
  }

  /// Handwriting reading: its own request and its own spoken result.
  Future<HandwritingResult?> readHandwriting(Uint8List bytes,
      {String filename = 'handwriting.jpg'}) async {
    HandwritingResult? result;
    final ok = await _run(() async {
      result = await api.handwriting(bytes, filename: filename, language: settings.language);
    });
    if (ok && result != null && settings.autoSpeakResults) {
      await speech.speak(result!.spoken(settings.language), urgent: true, natural: true);
    }
    return result;
  }

  Future<void> repeatLastDescription() async {
    final text = lastDescription;
    if (text == null || text.isEmpty) return;
    await speech.speak(text, urgent: true, natural: true);
  }

  Future<bool> saveSettings(Map<String, dynamic> patch) async {
    final ok = await _run(() async {
      settings = await api.updateSettings(patch);
      await _applySpeech();
    });
    return ok;
  }

  Future<void> loadContact() async {
    await _run(() async {
      contact = await api.emergencyContact();
    });
  }

  Future<bool> saveContact(Map<String, dynamic> patch) async {
    return _run(() async {
      contact = await api.updateEmergencyContact(patch);
    });
  }

  Future<List<AnalysisSummary>> loadHistory() async {
    try {
      return await api.history();
    } on ApiException catch (e) {
      error = e;
      notifyListeners();
      return const [];
    }
  }

  Future<Analysis?> loadAnalysis(int id) async {
    try {
      return await api.historyDetail(id);
    } on ApiException catch (e) {
      error = e;
      notifyListeners();
      return null;
    }
  }

  Future<bool> _run(Future<void> Function() action) async {
    if (busy) return false; // one request at a time: a second tap is ignored
    busy = true;
    error = null;
    notifyListeners();
    try {
      await action();
      busy = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      error = e;
      busy = false;
      notifyListeners();
      if (e.code == 'not_authenticated') {
        status = SessionStatus.signedOut;
        notifyListeners();
      }
      await speech.speak(e.spokenFor(language), urgent: true);
      return false;
    } catch (_) {
      error = const ApiException('unknown', 'Something went wrong.', retryable: true);
      busy = false;
      notifyListeners();
      return false;
    }
  }
}
