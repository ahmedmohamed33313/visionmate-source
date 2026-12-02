import 'dart:typed_data';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../core/i18n.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../models/models.dart';
import '../state/session.dart';
import '../state/session_scope.dart';
import '../theme.dart';
import '../widgets/vm_logo.dart';
import '../widgets/vm_widgets.dart';

enum AssistStage { idle, preview, analyzing, result, failed }

class PickedImage {
  PickedImage({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// How the app gets an image. The default reads the camera or gallery; tests
/// and the glasses link can supply their own.
typedef ImageBytesPicker = Future<PickedImage?> Function(ImageSource source);

Future<PickedImage?> pickWithCameraApp(ImageSource source) async {
  final picker = ImagePicker();
  final file = await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 85);
  if (file == null) return null;
  return PickedImage(bytes: await file.readAsBytes(), name: file.name);
}

class AssistScreen extends StatefulWidget {
  AssistScreen({super.key, this.picker});

  final ImageBytesPicker? picker;

  @override
  State<AssistScreen> createState() => _AssistScreenState();
}

class _AssistScreenState extends State<AssistScreen> {
  late final ImageBytesPicker _picker = widget.picker ?? pickWithCameraApp;
  final _question = TextEditingController();
  final SpeechToText _stt = SpeechToText();
  bool _listening = false;

  Future<void> _dictate() async {
    if (_listening) {
      await _stt.stop();
      if (mounted) setState(() => _listening = false);
      return;
    }
    bool ok = false;
    try {
      ok = await _stt.initialize();
    } catch (_) {}
    if (!ok) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('الميكروفون مش متاح. اكتب سؤالك بدل الصوت.'))));
      return;
    }
    setState(() => _listening = true);
    await _stt.listen(
      localeId: 'ar_EG',
      onResult: (r) {
        if (!mounted) return;
        setState(() {
          _question.text = r.recognizedWords;
          _listening = !r.finalResult;
        });
      },
    );
  }

  AssistStage _stage = AssistStage.idle;
  Uint8List? _bytes;
  String _filename = 'capture.jpg';
  Analysis? _result;
  ApiException? _error;
  String _failure = '';
  Timer? _ticker;
  int _elapsed = 0;

  @override
  void dispose() {
    _ticker?.cancel();
    _question.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await _picker(source);
      if (picked == null) return;
      if (!mounted) return;
      setState(() {
        _bytes = picked.bytes;
        _filename = picked.name.isEmpty ? 'capture.jpg' : picked.name;
        _stage = AssistStage.preview;
        _error = null;
      });
      await SessionScope.read(context).speech.speak(tr('الصورة جاهزة. اكتب سؤالك أو اضغط حلل'));
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = AssistStage.failed;
        _failure = tr('مش قادر أوصل للكاميرا. جرب تختار صورة من المعرض.');
      });
    }
  }

  Future<void> _analyze() async {
    final bytes = _bytes;
    if (bytes == null) return;
    if (SessionScope.read(context).busy) return; // ignore a second tap while one request runs
    _elapsed = 0;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsed++);
    });
    setState(() {
      _stage = AssistStage.analyzing;
      _error = null;
    });
    final session = SessionScope.read(context);
    final result = await session.analyze(
      bytes,
      filename: _filename,
      question: _question.text,
    );
    _ticker?.cancel();
    if (!mounted) return;
    setState(() {
      if (result != null) {
        _result = result;
        _stage = AssistStage.result;
      } else {
        _error = session.error;
        _stage = AssistStage.failed;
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
        _stage = AssistStage.idle;
        _bytes = null;
        _result = null;
        _question.clear();
      });

  @override
  Widget build(BuildContext context) {
    final session = SessionScope.of(context);
    final Widget view;
    switch (_stage) {
      case AssistStage.idle:
        view = _idle(context);
      case AssistStage.preview:
        view = _preview(context);
      case AssistStage.analyzing:
        view = _analyzing(context);
      case AssistStage.result:
        view = _resultView(context, session);
      case AssistStage.failed:
        view = _failedView(context, session);
    }
    return Scaffold(
      appBar: AppBar(title: Text(tr('المساعدة بالذكاء الاصطناعي'))),
      body: SafeArea(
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
      ),
    );
  }

  Widget _thumb({double height = 220, double opacity = 1}) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Opacity(
        opacity: opacity,
        child: Image.memory(_bytes!,
            height: height,
            width: double.infinity,
            fit: BoxFit.cover,
            semanticLabel: tr('الصورة اللي اخترتها')),
      ),
    );
  }

  Widget _idle(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Center(child: VmLogo(size: 84)),
        const SizedBox(height: 18),
        Semantics(
          header: true,
          child: Text(tr('صوّر اللي قدامك'),
              textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        ),
        const SizedBox(height: 6),
        Text(tr('أقدر أوصف المشهد، أو أجاوب على سؤال عن الصورة.'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 16, color: VmColors.textDim, height: 1.5)),
        const SizedBox(height: 26),
        FilledButton.icon(
          onPressed: () => _pick(ImageSource.camera),
          icon: const Icon(Icons.photo_camera_outlined, size: 26),
          label: Text(tr('التقط صورة')),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: () => _pick(ImageSource.gallery),
          icon: const Icon(Icons.photo_library_outlined, size: 24),
          label: Text(tr('اختار صورة من المعرض')),
        ),
        const SizedBox(height: 26),
        _questionField(),
      ],
    );
  }

  Widget _preview(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _thumb(height: 260),
        const SizedBox(height: 18),
        _questionField(),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _analyze,
          icon: const Icon(Icons.auto_awesome, size: 24),
          label: Text(_question.text.trim().isEmpty ? tr('حلل الصورة') : tr('جاوب على سؤالي')),
        ),
        const SizedBox(height: 10),
        OutlinedButton(onPressed: _reset, child: Text(tr('صورة تانية'))),
      ],
    );
  }

  /// Only real facts here: elapsed seconds and the request timeout. The
  /// backend reports no progress percentage, so none is shown.
  Widget _analyzing(BuildContext context) {
    final label = _question.text.trim().isEmpty ? tr('بحلل الصورة…') : tr('بشوف الصورة وبجاوب سؤالك…');
    return Semantics(
      liveRegion: true,
      label: label,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_bytes != null) _thumb(height: 220, opacity: 0.45),
          const SizedBox(height: 28),
          const Center(child: _PulsingEye()),
          const SizedBox(height: 22),
          Text(label,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            Lang.en ? '$_elapsed s elapsed. It stops after 40 s.' : 'عدّى $_elapsed ثانية. بيتوقف بعد 40 ثانية.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: VmColors.textDim),
          ),
        ],
      ),
    );
  }

  Widget _questionField() {
    return TextField(
      controller: _question,
      maxLength: 300,
      minLines: 1,
      maxLines: 3,
      textInputAction: TextInputAction.done,
      style: const TextStyle(fontSize: 18),
      decoration: InputDecoration(
        labelText: tr('سؤالك عن الصورة (اختياري)'),
        hintText: tr('مثلاً: في كرسي قدامي؟'),
        prefixIcon: const Icon(Icons.question_answer_outlined),
        suffixIcon: IconButton(
          tooltip: _listening ? tr('وقف التسجيل') : tr('اسأل بصوتك'),
          icon: Icon(_listening ? Icons.stop_circle : Icons.mic_none),
          color: _listening ? VmColors.danger : null,
          onPressed: _dictate,
        ),
      ),
    );
  }

  Widget _resultView(BuildContext context, Session session) {
    final result = _result!;
    final meta = <String>[
      if (result.provider.isNotEmpty) result.provider,
      if (result.model.isNotEmpty && result.model != 'none') result.model,
      if (result.latencyMs > 0)
        '${(result.latencyMs / 1000).toStringAsFixed(1)} s',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_bytes != null) _thumb(height: 200),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(tr('النتيجة'), style: Theme.of(context).textTheme.titleLarge),
              ),
            ),
            StatusPill(
              label: result.provider == 'fallback' ? tr('بدون مفتاح AI') : tr('تم التحليل'),
              ok: result.provider != 'fallback',
            ),
          ],
        ),
        if (result.question.isNotEmpty) ...[
          const SizedBox(height: 12),
          VmPanel(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.help_outline, size: 22, color: VmColors.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(result.question,
                      style: TextStyle(fontSize: 16, color: VmColors.textDim, height: 1.5)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        VmPanel(
          accent: true,
          padding: const EdgeInsets.all(20),
          child: Semantics(
            liveRegion: true,
            child: SelectableText(result.description, style: const TextStyle(fontSize: 19, height: 1.75)),
          ),
        ),
        if (meta.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(meta, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: VmColors.textDim)),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => session.speech.speak(result.description, urgent: true, natural: true),
          icon: const Icon(Icons.volume_up_outlined, size: 26),
          label: Text(tr('اسمع الوصف تاني')),
        ),
        ValueListenableBuilder<String>(
          valueListenable: session.speech.voiceNote,
          builder: (context, note, _) => note.isEmpty
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(note,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: VmColors.textDim)),
                ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _copy(result.description),
                icon: const Icon(Icons.copy_outlined, size: 20),
                label: Text(tr('نسخ')),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _share(result.description),
                icon: const Icon(Icons.ios_share, size: 20),
                label: Text(tr('مشاركة')),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextButton(onPressed: _reset, child: Text(tr('صورة جديدة'))),
      ],
    );
  }

  Widget _failedView(BuildContext context, Session session) {
    final message = _error?.spokenFor(session.language) ?? _failure;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_bytes != null) ...[_thumb(height: 180, opacity: 0.6), const SizedBox(height: 16)],
        ErrorBanner(
          message: message,
          onRetry: () {
            if (_bytes == null) {
              setState(() => _stage = AssistStage.idle);
            } else {
              _analyze();
            }
          },
        ),
        const SizedBox(height: 14),
        if (_error?.retryable == false)
          Text(tr('لو المشكلة في الصورة نفسها، جرب صورة أوضح أو أصغر.'),
              style: TextStyle(color: VmColors.textDim, height: 1.5)),
        const SizedBox(height: 6),
        TextButton(onPressed: _reset, child: Text(tr('صورة تانية'))),
      ],
    );
  }
}

/// Slow breathing glow around the eye mark while a request is running.
class _PulsingEye extends StatefulWidget {
  const _PulsingEye();

  @override
  State<_PulsingEye> createState() => _PulsingEyeState();
}

class _PulsingEyeState extends State<_PulsingEye> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Container(
          padding: const EdgeInsets.all(26),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: VmColors.accent.withOpacity(0.10 + 0.22 * t),
                blurRadius: 24 + 28 * t,
                spreadRadius: 2 + 8 * t,
              ),
            ],
          ),
          child: Transform.scale(scale: 0.94 + 0.08 * t, child: child),
        );
      },
      child: VmLogo(size: 92),
    );
  }
}
