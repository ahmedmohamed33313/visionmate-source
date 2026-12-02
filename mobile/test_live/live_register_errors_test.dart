import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:visionmate_app/core/http_api.dart';
import 'package:visionmate_app/core/token_store.dart';
import 'package:visionmate_app/models/models.dart';

void main() {
  test('register validation errors reach the app per field', () async {
    HttpOverrides.global = null;
    final api = HttpVisionMateApi(
        baseUrl: 'https://visionmate33313.pythonanywhere.com', tokens: MemoryTokenStore());
    try {
      await api.register(email: 'common${DateTime.now().millisecondsSinceEpoch}@example.com', password: '12345678a', fullName: 'Alaa');
      fail('expected a validation error');
    } on ApiException catch (e) {
      expect(e.code, 'validation_error');
      expect(e.fields['password'], isNotEmpty);
      // ignore: avoid_print
      print('ar: ${e.spokenFor('ar')}\nen: ${e.spokenFor('en')}');
    }
  }, timeout: const Timeout(Duration(seconds: 60)));
}
