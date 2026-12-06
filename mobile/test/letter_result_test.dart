// The letter screen parses whatever the server sends. This pins the contract
// against a real response body captured from POST /api/vision/letter/.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:visionmate_app/models/models.dart';

void main() {
  final body = jsonDecode(File('test/fixtures/letter_sample.json').readAsStringSync())
      as Map<String, dynamic>;

  test('letter response parses into LetterResult', () {
    final r = LetterResult.fromJson(body);
    expect(r.letter, 'ب');
    expect(r.nameAr, 'باء');
    expect(r.nameEn, 'beh');
    expect(r.confidence, closeTo(0.986, 1e-9));
    expect(r.top3.length, 3);
    expect(r.top3.first.letter, 'ب');
    expect(r.top3.first.probability, closeTo(0.986, 1e-9));
    expect(r.speak, 'الحرف باء');
    expect(r.model, 'ahcd-cnn-291k');
    expect(r.latencyMs, 212);
    expect(r.mergedDots, 1);
  });

  test('a confident letter is spoken as fact, a weak one with a hedge', () {
    final sure = LetterResult.fromJson(body);
    expect(sure.spokenText(), 'الحرف باء');
    expect(sure.spokenText(english: true), 'The letter is beh');

    final unsure = LetterResult.fromJson({...body, 'confidence': 0.41});
    expect(unsure.spokenText(), contains('مش متأكد'));
    expect(unsure.spokenText(english: true), contains('not sure'));
  });

  test('a letter_not_found error body does not crash the parser', () {
    final r = LetterResult.fromJson({'error': {'code': 'letter_not_found'}});
    expect(r.letter, '');
    expect(r.top3, isEmpty);
  });
}
