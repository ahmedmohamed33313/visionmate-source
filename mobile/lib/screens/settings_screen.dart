import 'package:flutter/material.dart';
import '../core/i18n.dart';

import '../state/session.dart';
import '../state/session_scope.dart';
import '../widgets/vm_widgets.dart';

class SettingsScreen extends StatelessWidget {
  SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final Session session = SessionScope.of(context);
    final settings = session.settings;

    Future<void> save(Map<String, dynamic> patch) async {
      final ok = await session.saveSettings(patch);
      if (!ok && context.mounted && session.error != null) {
        await session.speech.speak(session.error!.spokenFor(session.language), urgent: true);
      }
    }

    return Scaffold(
      appBar: AppBar(title: Text(tr('الإعدادات'))),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            SectionTitle(tr('اللغة')),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'ar', label: Text('العربية')),
                ButtonSegment(value: 'en', label: Text('English')),
              ],
              selected: {settings.language},
              onSelectionChanged: (value) => save({'language': value.first}),
            ),
            SizedBox(height: 26),
            SectionTitle(tr('المظهر')),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'dark', label: Text(tr('داكن')), icon: Icon(Icons.dark_mode_outlined)),
                ButtonSegment(value: 'light', label: Text(tr('فاتح')), icon: Icon(Icons.light_mode_outlined)),
              ],
              selected: {session.themeName},
              onSelectionChanged: (value) => session.setThemeName(value.first),
            ),
            SizedBox(height: 26),
            SectionTitle(tr('مستوى التفصيل')),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'brief', label: Text(tr('مختصر'))),
                ButtonSegment(value: 'detailed', label: Text(tr('مفصّل'))),
              ],
              selected: {settings.detailLevel},
              onSelectionChanged: (value) => save({'detail_level': value.first}),
            ),
            SizedBox(height: 26),
            SectionTitle(tr('سرعة الكلام')),
            Slider(
              value: settings.speechRate,
              min: 0.2,
              max: 1.0,
              divisions: 8,
              label: settings.speechRate.toStringAsFixed(1),
              onChanged: (value) => save({'speech_rate': value}),
            ),
            SizedBox(height: 16),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.autoSpeakResults,
              title: Text(tr('اقرأ النتيجة بصوت عالي'), style: TextStyle(fontSize: 19)),
              subtitle: Text(tr('يتكلم لوحده أول ما الوصف ييجي')),
              onChanged: (value) => save({'auto_speak_results': value}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.announceScreens,
              title: Text(tr('قول اسم الشاشة'), style: TextStyle(fontSize: 19)),
              subtitle: Text(tr('يعلن كل شاشة جديدة تفتحها')),
              onChanged: (value) => save({'announce_screens': value}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.highContrast,
              title: Text(tr('تباين عالي'), style: TextStyle(fontSize: 19)),
              subtitle: Text(tr('خلفية سوداء وكتابة صفراء')),
              onChanged: (value) => save({'high_contrast': value}),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: settings.saveImages,
              title: Text(tr('احتفظ بالصور'), style: TextStyle(fontSize: 19)),
              subtitle: Text(tr('لو قفلتها، الصورة تتمسح بعد التحليل')),
              onChanged: (value) => save({'save_images': value}),
            ),
            SizedBox(height: 20),
            if (session.busy) Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }
}
