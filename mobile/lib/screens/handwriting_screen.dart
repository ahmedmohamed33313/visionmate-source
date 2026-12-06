import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';

import '../core/i18n.dart';
import '../models/models.dart';
import '../state/session.dart';
import '../state/session_scope.dart';
import '../theme.dart';
import '../widgets/vm_widgets.dart';
import 'assist_screen.dart' show ImageBytesPicker, PickedImage;

enum HandwritingStage { idle, preview, working, result, failed }

/// Reads handwriting. Separate from the scene description: this screen exists
/// only to turn ink into words, and it says them out loud.
class HandwritingScreen extends StatefulWidget {
  HandwritingScreen({super.key, this.picker, this.embedded = false});

  final ImageBytesPicker? picker;

  /// When true the screen renders without its own Scaffold and app bar, so the
  /// handwriting hub can show it under the mode switch. Same body either way.
  final bool embedded;

  @override
  State<HandwritingScreen> createState() => _HandwritingScreenState();
}

class _HandwritingScreenState extends State<HandwritingScreen> {
  late final ImageBytesPicker _picker = widget.picker ?? _pickWithCamera;

  HandwritingStage _stage = HandwritingStage.idle;
  Uint8List? _bytes;
  String _filename = 'handwriting.jpg';
  HandwritingResult? _result;
  String _failure = '';
  Timer? _ticker;
  int _elapsed = 0;

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Handwriting needs more detail than a room photo, so this picker asks for
  /// a bigger image than the scene one.
  Future<PickedImage?> _pickWithCamera(ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: source, maxWidth: 2400, imageQuality: 92);
    if (file == null) return null;
    return PickedImage(bytes: await file.readAsBytes(), name: file.name);
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await _picker(source);
      if (picked == null || !mounted) return;
      setState(() {
        _bytes = picked.bytes;
        _filename = picked.name.isEmpty ? 'handwriting.jpg' : picked.name;
        _stage = HandwritingStage.preview;
        _result = null;
      });
      await SessionScope.read(context).speech.speak(tr('الصورة جاهزة. اضغط اقرا المكتوب'));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = HandwritingStage.failed;
        _failure = tr('مش قادر أوصل للكاميرا. جرب تختار صورة من المعرض.');
      });
    }
  }

  Future<void> _read() async {
    final bytes = _bytes;
    if (bytes == null) return;
    final session = SessionScope.read(context);
    if (session.busy) return;
    _elapsed = 0;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed++);
    });
    setState(() => _stage = HandwritingStage.working);
    final result = await session.readHandwriting(bytes, filename: _filename);
    _ticker?.cancel();
    if (!mounted) return;
    setState(() {
      if (result != null) {
        _result = result;
        _stage = HandwritingStage.result;
      } else {
        _failure = session.error?.spokenFor(session.language) ??
            tr('مش قادر أقرا الصورة. جرب تاني.');
        _stage = HandwritingStage.failed;
      }
    });
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('تم النسخ'))));
  }

  Future<void> _share(String text) async {
    try {
      await Share.share(text);
    } catch (_) {
      await _copy(text);
    }
  }

  void _reset() => setState(() {
        _stage = HandwritingStage.idle;
        _bytes = null;
        _result = null;
      });

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final Widget view;
    switch (_stage) {
      case HandwritingStage.idle:
        view = _idle();
      case HandwritingStage.preview:
        view = _preview();
      case HandwritingStage.working:
        view = _working();
      case HandwritingStage.result:
        view = _resultView(session);
      case HandwritingStage.failed:
        view = _failedView();
    }
    final body = SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            child: KeyedSubtree(key: ValueKey(_stage), child: view),
          ),
        ],
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      appBar: AppBar(title: Text(tr('قراءة خط اليد'))),
      body: body,
    );
  }

  Widget _idle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VmPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.gesture, color: VmColors.accent, size: 30),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(tr('اقرا اللي مكتوب بإيدك'),
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                tr('صوّر ورقة مكتوبة بخط الإيد، وأنا أقرا الكلام وأقوله لك بصوت. '
                    'ده غير زر الوصف: هنا الهدف هو النص نفسه، عربي أو إنجليزي.'),
                style: TextStyle(fontSize: 16, height: 1.6, color: VmColors.textDim),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton.icon(
          onPressed: () => _pick(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined, size: 28),
          label: Text(tr('صوّر الورقة')),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _pick(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined, size: 26),
          label: Text(tr('اختار صورة من المعرض')),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        ),
      ],
    );
  }

  Widget _preview() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Image.memory(_bytes!, height: 320, fit: BoxFit.contain),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: _read,
          icon: const Icon(Icons.text_fields, size: 28),
          label: Text(tr('اقرا المكتوب')),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _reset,
          icon: const Icon(Icons.refresh),
          label: Text(tr('صورة تانية')),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        ),
      ],
    );
  }

  Widget _working() {
    return VmPanel(
      child: Column(
        children: [
          const SizedBox(height: 8),
          const CircularProgressIndicator(),
          const SizedBox(height: 18),
          Text(tr('بقرا الخط...'), style: const TextStyle(fontSize: 20)),
          const SizedBox(height: 6),
          Text('$_elapsed ${tr('ثانية')}',
              style: TextStyle(fontSize: 15, color: VmColors.textDim)),
        ],
      ),
    );
  }

  Widget _resultView(Session session) {
    final result = _result!;
    final meta = '${result.engine} · ${result.model} · ${result.latencyMs}ms';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        VmPanel(
          child: Semantics(
            liveRegion: true,
            child: SelectableText(result.text,
                style: const TextStyle(fontSize: 20, height: 1.8)),
          ),
        ),
        if (result.unclear) ...[
          const SizedBox(height: 8),
          Text(tr('فيه كلمات مش واضحة، متعلّمة بـ ؟'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: VmColors.textDim)),
        ],
        const SizedBox(height: 8),
        Text(meta, textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: VmColors.textDim)),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => session.speech
              .speak(result.spoken(session.settings.language), urgent: true, natural: true),
          icon: const Icon(Icons.volume_up_outlined, size: 26),
          label: Text(tr('اسمع المكتوب تاني')),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copy(result.text),
                icon: const Icon(Icons.copy_outlined, size: 20),
                label: Text(tr('نسخ')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _share(result.text),
                icon: const Icon(Icons.ios_share, size: 20),
                label: Text(tr('مشاركة')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: _reset,
          icon: const Icon(Icons.refresh),
          label: Text(tr('ورقة تانية')),
        ),
      ],
    );
  }

  Widget _failedView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ErrorBanner(message: _failure, onRetry: _read),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _reset,
          icon: const Icon(Icons.refresh),
          label: Text(tr('صورة تانية')),
          style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        ),
      ],
    );
  }
}
