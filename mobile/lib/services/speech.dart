import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_tts/flutter_tts.dart';

/// Spoken output. Descriptions, status and errors all go through here so two
/// voices never talk over each other.
abstract class Speech {
  /// [natural] asks for the server (Gemini) voice, used for image descriptions.
  Future<void> speak(String text, {bool urgent = false, bool natural = false});
  Future<void> stop();

  /// Short visible note about which voice was used (empty when nothing to say).
  ValueNotifier<String> get voiceNote;
  Future<void> setRate(double rate);
  Future<void> setLanguage(String language);
  bool get enabled;
  set enabled(bool value);
}

/// Fetches natural speech audio (WAV) for [text]; null means "use the phone voice".
typedef NaturalVoice = Future<List<int>?> Function(String text, String language);

class TtsSpeech implements Speech {
  TtsSpeech({this.fetchNatural});

  final NaturalVoice? fetchNatural;
  final FlutterTts _tts = FlutterTts();
  AudioPlayer? _player;
  int _ticket = 0;
  DateTime? _naturalPausedUntil;
  bool _configured = false;
  String _language = 'ar';
  double _rate = 0.5;

  @override
  bool enabled = true;

  @override
  final ValueNotifier<String> voiceNote = ValueNotifier<String>('');

  Future<void> _configure() async {
    if (_configured) return;
    await _tts.setSpeechRate(_rate);
    await _tts.setVolume(1.0);
    await _tts.setPitch(1.0);
    await _tts.awaitSpeakCompletion(true);
    await _applyLanguage();
    _configured = true;
  }

  Future<void> _applyLanguage() async {
    final locale = _language == 'ar' ? 'ar-EG' : 'en-US';
    try {
      await _tts.setLanguage(locale);
    } catch (_) {
      await _tts.setLanguage(_language == 'ar' ? 'ar' : 'en');
    }
  }

  String _note(String kind, [String detail = '']) {
    final ar = _language == 'ar';
    switch (kind) {
      case 'ok':
        return ar ? 'الصوت: Gemini الطبيعي' : 'Voice: natural (Gemini)';
      case 'loading':
        return ar ? 'بجهز الصوت الطبيعي...' : 'Preparing the natural voice...';
      default:
        final base = ar
            ? 'الصوت الطبيعي مش متاح دلوقتي، بقرا بصوت التليفون'
            : 'Natural voice unavailable, using the phone voice';
        return detail.isEmpty ? base : '$base ($detail)';
    }
  }

  @override
  Future<void> speak(String text, {bool urgent = false, bool natural = false}) async {
    if (!enabled || text.trim().isEmpty) return;
    final ticket = ++_ticket;
    await _configure();
    if (urgent) await _stopAll();
    if (natural && fetchNatural != null) {
      final failure = await _speakNatural(text, ticket);
      if (ticket != _ticket) return;
      if (failure == null) return;
      voiceNote.value = _note('fallback', failure);
    } else {
      voiceNote.value = '';
    }
    if (ticket != _ticket) return;
    await _tts.speak(text);
  }

  /// Returns null when the natural voice played, or a short reason when it did not.
  Future<String?> _speakNatural(String text, int ticket) async {
    final pause = _naturalPausedUntil;
    if (pause != null && DateTime.now().isBefore(pause)) return 'quota';
    voiceNote.value = _note('loading');
    List<int>? bytes;
    for (var attempt = 0; attempt < 2 && bytes == null; attempt++) {
      bytes = await fetchNatural!(text, _language);
      if (ticket != _ticket) return null;
    }
    if (bytes == null) return 'server';
    try {
      final dir = Directory.systemTemp;
      final file = File('${dir.path}/vm_voice_${DateTime.now().microsecondsSinceEpoch}.wav');
      await file.writeAsBytes(bytes, flush: true);
      final player = _player ??= AudioPlayer();
      await player.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.gain).build());
      final done = Completer<void>();
      final sub = player.onPlayerComplete.listen((_) {
        if (!done.isCompleted) done.complete();
      });
      await player.setPlaybackRate(0.75 + _rate * 0.5);
      await player.play(DeviceFileSource(file.path));
      voiceNote.value = _note('ok');
      await done.future.timeout(const Duration(minutes: 3), onTimeout: () {});
      await sub.cancel();
      try {
        await file.delete();
      } catch (_) {}
      return null;
    } catch (e) {
      return 'player';
    }
  }

  Future<void> _stopAll() async {
    await _tts.stop();
    try {
      await _player?.stop();
    } catch (_) {}
  }

  @override
  Future<void> stop() async {
    _ticket++;
    await _stopAll();
  }

  @override
  Future<void> setRate(double rate) async {
    _rate = rate;
    await _tts.setSpeechRate(rate);
  }

  @override
  Future<void> setLanguage(String language) async {
    _language = language;
    await _applyLanguage();
  }
}

/// Used in tests and when the device has no speech engine.
class SilentSpeech implements Speech {
  final List<String> spoken = [];

  @override
  bool enabled = true;

  @override
  final ValueNotifier<String> voiceNote = ValueNotifier<String>('');

  @override
  Future<void> speak(String text, {bool urgent = false, bool natural = false}) async {
    if (enabled) spoken.add(text);
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> setRate(double rate) async {}

  @override
  Future<void> setLanguage(String language) async {}
}

/// Announces what just appeared on screen for screen-reader users.
class AudioNavigation {
  AudioNavigation(this.speech);

  final Speech speech;

  Future<void> announce(String screenLabel, {String? detail}) async {
    final text = detail == null ? screenLabel : '$screenLabel. $detail';
    SemanticsService.announce(text, TextDirection.rtl);
    await speech.speak(text);
  }
}
