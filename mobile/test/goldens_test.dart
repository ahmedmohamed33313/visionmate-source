// Renders every screen to a PNG with the real widgets, a real Arabic font and
// a phone-sized canvas. Run:
//   flutter test --update-goldens test/goldens_test.dart
// Images land in test/goldens/.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:visionmate_app/core/i18n.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:visionmate_app/models/models.dart';
import 'package:visionmate_app/screens/assist_screen.dart';
import 'package:visionmate_app/screens/device_screen.dart';
import 'package:visionmate_app/screens/emergency_contact_screen.dart';
import 'package:visionmate_app/screens/history_detail_screen.dart';
import 'package:visionmate_app/screens/history_screen.dart';
import 'package:visionmate_app/screens/handwriting_screen.dart';
import 'package:visionmate_app/screens/letter_screen.dart';
import 'package:visionmate_app/screens/home_screen.dart';
import 'package:visionmate_app/screens/login_screen.dart';
import 'package:visionmate_app/screens/register_screen.dart';
import 'package:visionmate_app/screens/settings_screen.dart';
import 'package:visionmate_app/screens/splash_screen.dart';
import 'package:visionmate_app/services/device_service.dart';
import 'package:visionmate_app/services/speech.dart';
import 'package:visionmate_app/state/session.dart';
import 'package:visionmate_app/state/session_scope.dart';
import 'package:visionmate_app/theme.dart';

import 'fake_api.dart';

ThemeData _withFont(ThemeData base) => base; // the real theme already uses the bundled IBM Plex Sans Arabic

Widget _harness(Session session, Widget child, ThemeData theme) {
  Lang.en = session.language == 'en';
  return SessionScope(
    session: session,
    child: MaterialApp(
      key: UniqueKey(),
      debugShowCheckedModeBanner: false,
      theme: _withFont(theme),
      locale: Locale(session.language),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    ),
  );
}

Session _session({FakeApi? api, bool signedIn = true}) {
  final session = Session(api: api ?? FakeApi(), speech: SilentSpeech());
  if (signedIn) {
    session.status = SessionStatus.signedIn;
    session.user = const User(id: 1, email: 'shehab@example.com', fullName: 'شهاب');
    session.lastDescription =
        'كرسي خشب على يمينك، والباب قدامك على بعد خطوتين، والأرضية مستوية.';
  }
  return session;
}

void main() {
  setUpAll(() async {
    final plex = FontLoader('IBMPlexSansArabic');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File('assets/fonts/IBMPlexSansArabic-$w.ttf').readAsBytesSync();
      plex.addFont(Future<ByteData>.value(ByteData.sublistView(Uint8List.fromList(bytes))));
    }
    await plex.load();

    final iconPath = '${Platform.environment['FLUTTER_ROOT'] ?? ''}'
        '/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
    if (File(iconPath).existsSync()) {
      final icons = File(iconPath).readAsBytesSync();
      await (FontLoader('MaterialIcons')
            ..addFont(Future<ByteData>.value(ByteData.sublistView(Uint8List.fromList(icons)))))
          .load();
    }
  });

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget child, {
    Session? session,
    ThemeData? theme,
    bool settle = true,
    Size size = const Size(1080, 2160),
    double dpr = 3.0,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = dpr;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(SizedBox.shrink());
    await tester.pumpWidget(
      _harness(session ?? _session(), child, theme ?? VmTheme.build(VmMode.dark)),
    );
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  }

  Future<void> assistFlow(WidgetTester tester, Session session, String golden) async {
    final room = Uint8List.fromList(File('test/fixtures/room.png').readAsBytesSync());
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_harness(
      session,
      AssistScreen(
        picker: (ImageSource source) async => PickedImage(bytes: room, name: 'room.png'),
      ),
      VmTheme.build(VmMode.dark),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('التقط صورة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('حلل الصورة'));
    await tester.pumpAndSettle();
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$golden.png'));
  }

  Future<void> handwritingHub(WidgetTester tester, Session session, String golden,
      {bool letter = false}) async {
    tester.view.physicalSize = const Size(1080, 2160);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(_harness(
      session,
      HandwritingHubScreen(pageMode: (context) => HandwritingScreen(embedded: true)),
      VmTheme.build(VmMode.dark),
    ));
    await tester.pumpAndSettle();
    if (letter) {
      await tester.tap(find.text('حرف واحد'));
      await tester.pumpAndSettle();
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$golden.png'));
  }

  testWidgets('screens en', (tester) async {
    final en = _session();
    en.settings = en.settings.copyWith(language: 'en');
    en.user = const User(id: 1, email: 'ahmed@example.com', fullName: 'Ahmed Mohamed');
    Session mkOut() {
      final o = _session(signedIn: false);
      o.settings = o.settings.copyWith(language: 'en');
      return o;
    }
    final out = mkOut();
    await shoot(tester, 'en_01_splash', SplashScreen(), session: out, settle: false);
    await shoot(tester, 'en_02_login', LoginScreen(), session: mkOut(), theme: VmTheme.build(VmMode.dark));
    await shoot(tester, 'en_04_home', HomeScreen(device: DeviceService()), session: en);
    await shoot(tester, 'en_10_settings', SettingsScreen(), session: en);
    Lang.en = false;
  });

  testWidgets('screens a', (tester) async {
    final device = DeviceService(
      initial: const GlassesDevice(),
    );
    await shoot(tester, '01_splash', SplashScreen(),
        session: _session(signedIn: false), settle: false);
    await shoot(tester, '02_login', LoginScreen(),
        session: _session(signedIn: false), theme: VmTheme.build(VmMode.dark));
    await shoot(tester, '03_register', RegisterScreen(),
        session: _session(signedIn: false), theme: VmTheme.build(VmMode.dark));
    await shoot(tester, '04_home', HomeScreen(device: device));
    await shoot(tester, '05_assist_idle', AssistScreen());
  });

  testWidgets('screens b', (tester) async {
    await assistFlow(tester, _session(), '06_assist_result');
    await assistFlow(
      tester,
      _session(api: FakeApi(failWith: const ApiException('ai_timeout', 'slow', retryable: true))),
      '07_assist_failed',
    );
  });

  testWidgets('screens h', (tester) async {
    await handwritingHub(tester, _session(), '20_handwriting_page');
    await handwritingHub(tester, _session(), '21_handwriting_letter', letter: true);
  });

  testWidgets('screens c', (tester) async {
    final device = DeviceService(
      initial: const GlassesDevice(),
    );
    final historyApi = FakeApi(history: [
      AnalysisSummary(
        id: 3,
        status: 'success',
        question: 'في كرسي قدامي؟',
        preview: 'أيوه، في كرسي خشب على يمينك على بعد خطوة.',
        createdAt: DateTime(2026, 12, 1, 15, 20),
        hasImage: true,
      ),
      AnalysisSummary(
        id: 2,
        status: 'success',
        question: '',
        preview: 'باب أزرق قدامك، والأرضية مستوية، مفيش عوائق.',
        createdAt: DateTime(2026, 12, 1, 14, 5),
        hasImage: true,
      ),
      AnalysisSummary(
        id: 1,
        status: 'success',
        question: '',
        preview: 'مطبخ: رخام على اليمين، وحوض على الشمال.',
        createdAt: DateTime(2026, 11, 30, 19, 40),
        hasImage: true,
      ),
    ]);
    final contactApi = FakeApi()
      ..storedContact = const EmergencyContact(
        name: 'منى',
        phone: '01000000000',
        relationship: 'أختي',
        notifyOnFailure: true,
      );
    final highContrast = _session();
    highContrast.settings = highContrast.settings.copyWith(highContrast: true);

    await shoot(tester, '08_history', HistoryScreen(), session: _session(api: historyApi));
    await shoot(tester, '09_history_detail', HistoryDetailScreen(analysisId: 3));
    await shoot(tester, '10_settings', SettingsScreen());
    await shoot(tester, '11_emergency_contact', EmergencyContactScreen(),
        session: _session(api: contactApi));
    await shoot(tester, '12_device', DeviceScreen(device: device));
    await shoot(tester, '13_home_high_contrast', HomeScreen(device: device),
        session: highContrast, theme: VmTheme.build(VmMode.highContrast));
  });

  testWidgets('screens d: light theme, small phone, large text', (tester) async {
    VmColors.mode = VmMode.light;
    addTearDown(() => VmColors.mode = VmMode.dark);
    await shoot(tester, '14_home_light', HomeScreen(device: DeviceService()),
        theme: VmTheme.build(VmMode.light));
    await shoot(tester, '15_login_light', LoginScreen(),
        session: _session(signedIn: false), theme: VmTheme.build(VmMode.light));
    VmColors.mode = VmMode.dark;
    await shoot(tester, '16_home_small_bigtext', HomeScreen(device: DeviceService()),
        size: const Size(720, 1280), dpr: 2.0, textScale: 1.6);
    await shoot(tester, '17_login_small_bigtext', LoginScreen(),
        session: _session(signedIn: false), size: const Size(720, 1280), dpr: 2.0, textScale: 1.6);
  });
}
