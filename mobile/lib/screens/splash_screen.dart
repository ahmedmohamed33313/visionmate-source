import 'package:flutter/material.dart';
import '../widgets/vm_logo.dart';
import '../core/i18n.dart';

import '../state/session.dart';
import '../state/session_scope.dart';
import '../theme.dart';
import '../widgets/vm_widgets.dart';
import 'home_screen.dart';
import 'login_screen.dart';

class SplashScreen extends StatefulWidget {
  SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  Future<void> _start() async {
    final Session session = SessionScope.read(context);
    await session.bootstrap();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => session.isSignedIn ? HomeScreen() : LoginScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Semantics(
          label: tr('VisionMate. جاري التحقق من الجلسة'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Reveal(child: VmLogo(size: 150)),
              const SizedBox(height: 26),
              Reveal(
                index: 1,
                child: Text('VisionMate',
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w700, color: VmColors.text)),
              ),
              const SizedBox(height: 8),
              Reveal(
                index: 2,
                child: Text(tr('عالم أذكى للجميع'),
                    style: TextStyle(fontSize: 18, color: VmColors.textDim), textAlign: TextAlign.center),
              ),
              const SizedBox(height: 56),
              const SizedBox(width: 30, height: 30, child: CircularProgressIndicator(strokeWidth: 3)),
              const SizedBox(height: 14),
              Text(tr('جاري التحقق من الجلسة…'), style: TextStyle(fontSize: 15, color: VmColors.textDim)),
            ],
          ),
        ),
      ),
    );
  }
}
