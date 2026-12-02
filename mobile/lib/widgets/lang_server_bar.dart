import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../state/session_scope.dart';

/// Language, theme and server address controls for the sign-in screens.
/// The server field stays here as an override; the app ships with a default.
class LangServerBar extends StatelessWidget {
  const LangServerBar({super.key});

  Future<void> _editServer(BuildContext context) async {
    final session = SessionScope.read(context);
    final c = TextEditingController(text: session.serverUrl);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('عنوان السيرفر')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: c,
            keyboardType: TextInputType.url,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(hintText: 'https://example.com'),
          ),
          const SizedBox(height: 12),
          Text(tr('اكتب عنوان الباك إند (الكمبيوتر على نفس الواي فاي، أو رابط مستضاف).'),
              style: const TextStyle(fontSize: 14, height: 1.5)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('إلغاء'))),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 48)),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tr('احفظ')),
          ),
        ],
      ),
    );
    if (ok == true) await session.setServerUrl(c.text);
  }

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final en = session.language == 'en';
    final light = session.themeName == 'light';
    return Row(
      children: [
        TextButton.icon(
          onPressed: () => session.setUiLanguage(en ? 'ar' : 'en'),
          icon: const Icon(Icons.language, size: 22),
          label: Text(en ? 'العربية' : 'English'),
        ),
        const Spacer(),
        IconButton(
          tooltip: light ? tr('الوضع الداكن') : tr('الوضع الفاتح'),
          onPressed: () => session.setThemeName(light ? 'dark' : 'light'),
          icon: Icon(light ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
        ),
        IconButton(
          tooltip: tr('عنوان السيرفر'),
          onPressed: () => _editServer(context),
          icon: const Icon(Icons.dns_outlined),
        ),
      ],
    );
  }
}
