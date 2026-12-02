import 'package:flutter_test/flutter_test.dart';
import 'package:visionmate_app/core/http_api.dart';
import 'package:visionmate_app/core/token_store.dart';

class _Mem implements TokenStore {
  String? a, r;
  @override
  Future<void> save(String access, String refresh) async { a = access; r = refresh; }
  @override
  Future<void> clear() async { a = null; r = null; }
  @override
  Future<String?> get access async => a;
  @override
  Future<String?> get refresh async => r;
}

void main() {
  test('live: synthesize returns WAV bytes for Arabic text', () async {
    final api = HttpVisionMateApi(
        baseUrl: 'https://visionmate33313.pythonanywhere.com', tokens: _Mem());
    final email = 'tts${DateTime.now().millisecondsSinceEpoch}@example.com';
    await api.register(email: email, password: 'abc123');
    final bytes = await api.synthesize('أمامك كرسي خشب على يمينك والباب قدامك على بعد خطوتين.', 'ar');
    expect(bytes, isNotNull);
    expect(String.fromCharCodes(bytes!.sublist(0, 4)), 'RIFF');
    expect(bytes.length, greaterThan(20000));
  }, timeout: const Timeout(Duration(seconds: 90)));
}
