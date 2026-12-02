import 'package:flutter/material.dart';

import '../theme.dart';
import 'lang_server_bar.dart';
import 'vm_logo.dart';
import 'vm_widgets.dart';

/// Shared frame for sign-in and sign-up: a soft glow behind the eye mark,
/// language/theme/server controls on top, and the form in a single panel.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.showBack = false,
  });

  final String title;
  final String subtitle;
  final List<Widget> children;
  final bool showBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showBack ? AppBar(backgroundColor: Colors.transparent) : null,
      body: Stack(
        children: [
          PositionedDirectional(
            top: -120,
            start: 0,
            end: 0,
            child: IgnorePointer(
              child: Container(
                height: 380,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment.topCenter,
                    radius: 0.9,
                    colors: [VmColors.accent.withOpacity(VmColors.isLight ? 0.16 : 0.22), Colors.transparent],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const LangServerBar(),
                      const SizedBox(height: 10),
                      Reveal(child: Center(child: VmLogo(size: 96))),
                      const SizedBox(height: 18),
                      Reveal(
                        index: 1,
                        child: Semantics(
                          header: true,
                          child: Text(title,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.headlineSmall),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Reveal(
                        index: 1,
                        child: Text(subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16, color: VmColors.textDim, height: 1.5)),
                      ),
                      const SizedBox(height: 24),
                      Reveal(index: 2, child: VmPanel(padding: const EdgeInsets.all(18), child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ))),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
