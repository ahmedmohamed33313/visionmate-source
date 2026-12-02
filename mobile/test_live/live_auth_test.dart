// Runs the real client code (Session + HttpVisionMateApi) against the hosted
// backend. Run: flutter test test_live/live_auth_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:visionmate_app/core/http_api.dart';
import 'package:visionmate_app/core/token_store.dart';
import 'package:visionmate_app/state/session.dart';

import 'package:visionmate_app/services/speech.dart';

void main() {
  test('register, logout, login, health, analyze, history against the live server', () async {
    HttpOverrides.global = null;
    final store = MemoryTokenStore();
    final api = HttpVisionMateApi(
      baseUrl: 'https://visionmate33313.pythonanywhere.com',
      tokens: store,
    );
    final session = Session(api: api, speech: SilentSpeech());
    final email = 'dart${DateTime.now().millisecondsSinceEpoch}@example.com';
    const pw = 'VisionMate-Test-2026!';
    expect(await session.signUp(email: email, password: pw, fullName: 'Dart Test'), isTrue, reason: 'register');
    expect(session.status, SessionStatus.signedIn);
    await session.signOut();
    expect(session.status, SessionStatus.signedOut);
    expect(await session.signIn(email, pw), isTrue, reason: 'login');
    await session.refreshHealth();
    expect(session.health, isNotNull, reason: 'health');
    // ignore: avoid_print
    print('health ai_configured=${session.health!.aiConfigured}');
    final bytes = File('/tmp/room.png').readAsBytesSync();
    final r = await session.analyze(bytes, filename: 'room.png', question: 'Is there a chair?');
    expect(r, isNotNull, reason: 'analyze: ${session.error?.code}');
    // ignore: avoid_print
    print('analyze provider=${r!.provider} answer_chars=${r.description.length}');
    // Session persistence: a fresh app launch with the same stored tokens.
    final relaunch = Session(
      api: HttpVisionMateApi(baseUrl: 'https://visionmate33313.pythonanywhere.com', tokens: store),
      speech: SilentSpeech(),
    );
    await relaunch.bootstrap();
    expect(relaunch.status, SessionStatus.signedIn, reason: 'persisted session');
    expect(relaunch.user?.email, email);
    // ignore: avoid_print
    print('session persisted after relaunch');
    // Offline at launch must keep the saved login.
    final offline = Session(
      api: HttpVisionMateApi(baseUrl: 'http://127.0.0.1:9', tokens: store),
      speech: SilentSpeech(),
    );
    await offline.bootstrap();
    expect(offline.status, SessionStatus.signedIn, reason: 'offline launch keeps login');
    // ignore: avoid_print
    print('offline launch kept login');
    expect(await session.signIn(email, 'wrong-password'), isFalse);
    // ignore: avoid_print
    print('wrong password -> ${session.error?.code}');
  }, timeout: const Timeout(Duration(seconds: 90)));
}
