import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'core/api_config.dart';
import 'core/i18n.dart';
import 'core/prefs.dart';
import 'core/http_api.dart';
import 'core/token_store.dart';
import 'screens/splash_screen.dart';
import 'services/speech.dart';
import 'state/session.dart';
import 'state/session_scope.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final savedServer = await Prefs.server(builtIn: ApiConfig.baseUrl);
  final savedLang = await Prefs.lang();
  final savedTheme = await Prefs.theme();
  final api = HttpVisionMateApi(
    baseUrl: savedServer ?? ApiConfig.baseUrl,
    tokens: SecureTokenStore(),
  );
  final session = Session(api: api, speech: TtsSpeech(fetchNatural: api.synthesize));
  if (savedLang == 'en' || savedLang == 'ar') {
    session.settings = session.settings.copyWith(language: savedLang);
  }
  if (savedTheme == 'light') session.themeName = 'light';
  runApp(VisionMateApp(session: session));
}

class VisionMateApp extends StatelessWidget {
  const VisionMateApp({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    return SessionScope(
      session: session,
      child: AnimatedBuilder(
        animation: session,
        builder: (context, _) {
          Lang.en = session.language == 'en';
          final highContrast = session.settings.highContrast && session.isSignedIn;
          final mode = highContrast
              ? VmMode.highContrast
              : (session.themeName == 'light' ? VmMode.light : VmMode.dark);
          return MaterialApp(
            title: 'VisionMate',
            debugShowCheckedModeBanner: false,
            theme: VmTheme.build(mode),
            locale: Locale(session.language),
            supportedLocales: const [Locale('ar'), Locale('en')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) => MediaQuery.withClampedTextScaling(
              minScaleFactor: session.settings.largeText ? 1.0 : 0.9,
              maxScaleFactor: 1.6,
              child: child ?? const SizedBox.shrink(),
            ),
            home: SplashScreen(),
          );
        },
      ),
    );
  }
}
