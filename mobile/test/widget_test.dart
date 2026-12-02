import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:visionmate_app/models/models.dart';
import 'package:visionmate_app/screens/assist_screen.dart';
import 'package:visionmate_app/screens/history_screen.dart';
import 'package:visionmate_app/screens/home_screen.dart';
import 'package:visionmate_app/screens/login_screen.dart';
import 'package:visionmate_app/services/device_service.dart';
import 'package:visionmate_app/services/speech.dart';
import 'package:visionmate_app/state/session.dart';
import 'package:visionmate_app/state/session_scope.dart';
import 'package:visionmate_app/theme.dart';

import 'fake_api.dart';

Widget wrap(Session session, Widget child, {ThemeData? theme}) {
  return SessionScope(
    session: session,
    child: AnimatedBuilder(
      animation: session,
      builder: (context, _) => MaterialApp(
        theme: theme ?? VmTheme.build(VmMode.dark),
        home: child,
      ),
    ),
  );
}

Session sessionWith(FakeApi api) {
  final session = Session(api: api, speech: SilentSpeech());
  session.status = SessionStatus.signedIn;
  session.user = const User(id: 1, email: 'shehab@example.com', fullName: 'شهاب');
  return session;
}

void main() {
  testWidgets('login screen validates an empty form before calling the API', (tester) async {
    final api = FakeApi();
    final session = Session(api: api, speech: SilentSpeech());
    await tester.pumpWidget(wrap(session, LoginScreen()));

    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();

    expect(find.text('اكتب البريد الإلكتروني'), findsOneWidget);
    expect(find.text('اكتب كلمة المرور'), findsOneWidget);
  });

  testWidgets('signing in switches the session to signed in', (tester) async {
    final api = FakeApi();
    final session = Session(api: api, speech: SilentSpeech());
    await tester.pumpWidget(wrap(session, LoginScreen()));

    await tester.enterText(find.byType(TextFormField).first, 'shehab@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'VisionMate2026!');
    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();

    expect(session.isSignedIn, isTrue);
    expect(session.user?.email, 'shehab@example.com');
  });

  testWidgets('home shows device status and the main actions', (tester) async {
    final session = sessionWith(FakeApi());
    await tester.pumpWidget(wrap(session, HomeScreen(device: DeviceService())));

    expect(find.text('المساعدة بالذكاء الاصطناعي'), findsOneWidget);
    expect(find.text('مش متصلة'), findsWidgets);
    expect(find.text('آخر وصف'), findsOneWidget);
  });

  testWidgets('a failed sign in shows a spoken-style error and no crash', (tester) async {
    final api = FakeApi(failWith: const ApiException('offline', 'No connection.', retryable: true));
    final session = Session(api: api, speech: SilentSpeech());
    await tester.pumpWidget(wrap(session, LoginScreen()));

    await tester.enterText(find.byType(TextFormField).first, 'shehab@example.com');
    await tester.enterText(find.byType(TextFormField).last, 'VisionMate2026!');
    await tester.tap(find.text('دخول'));
    await tester.pumpAndSettle();

    expect(session.isSignedIn, isFalse);
    expect(find.textContaining('مفيش اتصال'), findsOneWidget);
  });

  testWidgets('assist screen starts on the capture actions', (tester) async {
    final session = sessionWith(FakeApi());
    await tester.pumpWidget(wrap(session, AssistScreen()));

    expect(find.text('التقط صورة'), findsOneWidget);
    expect(find.text('اختار صورة من المعرض'), findsOneWidget);
    expect(find.text('سؤالك عن الصورة (اختياري)'), findsOneWidget);
  });

  testWidgets('history shows an empty state when there is nothing yet', (tester) async {
    final session = sessionWith(FakeApi());
    await tester.pumpWidget(wrap(session, HistoryScreen()));
    await tester.pumpAndSettle();

    expect(find.textContaining('لسه مفيش حاجة في السجل'), findsOneWidget);
  });

  test('api errors become spoken sentences in both languages', () {
    const timeout = ApiException('ai_timeout', 'slow', retryable: true);
    expect(timeout.spokenFor('ar'), contains('اتأخر'));
    expect(timeout.spokenFor('en'), contains('took too long'));

    const auth = ApiException('not_authenticated', 'nope');
    expect(auth.spokenFor('ar'), contains('الجلسة'));
  });
}
