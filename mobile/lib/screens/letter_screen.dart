import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../core/i18n.dart';
import '../models/models.dart';
import '../state/session.dart';
import '../state/session_scope.dart';
import '../theme.dart';

/// Handwriting entry point with two modes:
///
///  * "صفحة كاملة" - a page of handwriting. This is the app's existing
///    line-reader flow, passed in as [pageMode] so it is reused, not copied.
///  * "حرف واحد"   - one handwritten letter, read by the small CNN on the
///    server (POST /api/vision/letter/), not by the language model.
///
/// Page mode stays the default: opening the screen lands on the line reader.
class HandwritingHubScreen extends StatefulWidget {
  const HandwritingHubScreen({
    super.key,
    required this.pageMode,
    this.initialMode = HandwritingMode.page,
    this.picker,
  });

  /// Builds the existing full-page line-reader screen. The build agent passes
  /// its current screen here, so there is exactly one implementation of it.
  final WidgetBuilder pageMode;

  final HandwritingMode initialMode;

  /// How the single-letter mode gets a photo; tests can inject one.
  final Future<XFile?> Function(ImageSource source)? picker;

  @override
  State<HandwritingHubScreen> createState() => _HandwritingHubScreenState();
}

enum HandwritingMode { page, letter }

class _HandwritingHubScreenState extends State<HandwritingHubScreen> {
  late HandwritingMode _mode = widget.initialMode;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: VmColors.bg,
      appBar: AppBar(
        backgroundColor: VmColors.bg,
        foregroundColor: VmColors.text,
        title: Text(tr('اقرأ خط')),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
              child: SegmentedButton<HandwritingMode>(
                segments: [
                  ButtonSegment<HandwritingMode>(
                    value: HandwritingMode.page,
                    icon: const Icon(Icons.article_outlined),
                    label: Text(tr('صفحة كاملة')),
                  ),
                  ButtonSegment<HandwritingMode>(
                    value: HandwritingMode.letter,
                    icon: const Icon(Icons.text_fields),
                    label: Text(tr('حرف واحد')),
                  ),
                ],
                selected: <HandwritingMode>{_mode},
                onSelectionChanged: (selection) {
                  if (selection.isEmpty) return;
                  setState(() => _mode = selection.first);
                },
              ),
            ),
            Expanded(
              child: _mode == HandwritingMode.page
                  ? widget.pageMode(context)
                  : LetterPanel(picker: widget.picker),
            ),
          ],
        ),
      ),
    );
  }
}

/// One letter: take or pick a photo, send it to the letter endpoint, show the
/// letter with its confidence and the next two guesses, and speak the answer.
class LetterPanel extends StatefulWidget {
  const LetterPanel({super.key, this.picker});

  final Future<XFile?> Function(ImageSource source)? picker;

  @override
  State<LetterPanel> createState() => _LetterPanelState();
}

class _LetterPanelState extends State<LetterPanel> {
  final ImagePicker _picker = ImagePicker();
  Uint8List? _bytes;
  String _filename = 'letter.jpg';
  LetterResult? _result;
  String _error = '';
  bool _busy = false;

  Future<void> _pick(ImageSource source) async {
    try {
      final XFile? file = widget.picker != null
          ? await widget.picker!(source)
          : await _picker.pickImage(source: source, maxWidth: 1600, imageQuality: 90);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _filename = file.name.isEmpty ? 'letter.jpg' : file.name;
        _result = null;
        _error = '';
      });
      await SessionScope.read(context)
          .speech
          .speak(tr('الصورة جاهزة. اضغط اقرأ الحرف'), urgent: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = tr('مش قادر أفتح الكاميرا. جرب تختار صورة من المعرض.'));
    }
  }

  Future<void> _read() async {
    final bytes = _bytes;
    if (bytes == null || _busy) return;
    final session = SessionScope.read(context);
    setState(() {
      _busy = true;
      _error = '';
      _result = null;
    });
    try {
      final result = await session.api.recognizeLetter(
        bytes,
        filename: _filename,
        language: session.language,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
        _busy = false;
      });
      await session.speech.speak(
        result.spokenText(english: session.language == 'en'),
        urgent: true,
        natural: true,
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      final String message = error.code == 'letter_not_found'
          ? tr('مفيش حرف واضح في الصورة. املأ الكادر بحرف واحد وجرب تاني.')
          : tr(error.message);
      setState(() {
        _busy = false;
        _error = message;
      });
      await session.speech.speak(message, urgent: true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = tr('حصل خطأ. جرب تاني.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    final result = _result;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        Text(
          tr('صوّر حرف واحد بخط إيدك، واملأ الكادر بيه. التطبيق يقولك الحرف بصوت.'),
          style: TextStyle(color: VmColors.textDim, fontSize: 15, height: 1.5),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _BigButton(
                icon: Icons.photo_camera_outlined,
                label: tr('صوّر حرف'),
                onTap: _busy ? null : () => _pick(ImageSource.camera),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _BigButton(
                icon: Icons.photo_library_outlined,
                label: tr('من المعرض'),
                onTap: _busy ? null : () => _pick(ImageSource.gallery),
              ),
            ),
          ],
        ),
        if (bytes != null) ...[
          const SizedBox(height: 20),
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(bytes, height: 200, fit: BoxFit.contain),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 54,
            child: FilledButton.icon(
              onPressed: _busy ? null : _read,
              style: FilledButton.styleFrom(
                backgroundColor: VmColors.accent,
                foregroundColor: VmColors.onAccent,
              ),
              icon: _busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.text_fields),
              label: Text(
                _busy ? tr('بيقرا…') : tr('اقرأ الحرف'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
        if (_error.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: VmColors.surfaceAlt,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: VmColors.danger),
            ),
            child: Text(_error,
                style: TextStyle(color: VmColors.text, fontSize: 16, height: 1.5)),
          ),
        ],
        if (result != null) ...[
          const SizedBox(height: 20),
          _ResultCard(result: result),
        ],
      ],
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 92,
        decoration: BoxDecoration(
          color: VmColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: VmColors.border),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: VmColors.accent),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.center,
                style: TextStyle(color: VmColors.text, fontSize: 15)),
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final LetterResult result;

  @override
  Widget build(BuildContext context) {
    final percent = (result.confidence * 100).round();
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: VmColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: VmColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 84,
                height: 84,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: VmColors.surfaceAlt,
                  shape: BoxShape.circle,
                  border: Border.all(color: VmColors.accent, width: 2),
                ),
                child: Text(
                  result.letter,
                  style: TextStyle(
                      fontSize: 46, fontWeight: FontWeight.w700, color: VmColors.text),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(result.nameAr,
                        style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: VmColors.text)),
                    const SizedBox(height: 6),
                    Text('${tr('الثقة')} $percent٪',
                        style: TextStyle(fontSize: 16, color: VmColors.textDim)),
                  ],
                ),
              ),
              IconButton(
                tooltip: tr('اسمع'),
                icon: Icon(Icons.volume_up_outlined, color: VmColors.accent),
                onPressed: () => SessionScope.read(context)
                    .speech
                    .speak(result.spokenText(), urgent: true, natural: true),
              ),
            ],
          ),
          if (result.top3.isNotEmpty) ...[
            const SizedBox(height: 18),
            Text(tr('أقرب ٣ احتمالات'),
                style: TextStyle(fontSize: 15, color: VmColors.textDim)),
            const SizedBox(height: 8),
            for (final guess in result.top3)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    SizedBox(
                      width: 44,
                      child: Text(guess.letter,
                          style: TextStyle(fontSize: 22, color: VmColors.text)),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: guess.probability.clamp(0.0, 1.0),
                          minHeight: 10,
                          backgroundColor: VmColors.surfaceAlt,
                          color: VmColors.accent,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 58,
                      child: Text('${(guess.probability * 100).round()}٪',
                          textAlign: TextAlign.end,
                          style: TextStyle(color: VmColors.textDim)),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
