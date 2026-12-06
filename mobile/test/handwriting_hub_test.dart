// The merged handwriting screen must keep the old line reader working end to
// end while adding the single-letter mode. This test drives both modes through
// the real widgets with a fake API, so a dropped handwriting() call fails here.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:visionmate_app/core/i18n.dart';
import 'package:visionmate_app/screens/assist_screen.dart' show PickedImage;
import 'package:visionmate_app/screens/handwriting_screen.dart';
import 'package:visionmate_app/screens/letter_screen.dart';
import 'package:visionmate_app/services/speech.dart';
import 'package:visionmate_app/state/session.dart';
import 'package:visionmate_app/state/session_scope.dart';
import 'package:visionmate_app/theme.dart';

import 'fake_api.dart';

void main() {
  final Uint8List image = File('test/fixtures/room.png').readAsBytesSync();

  Future<FakeApi> pumpHub(WidgetTester tester) async {
    Lang.en = false;
    final api = FakeApi();
    final session = Session(api: api, speech: SilentSpeech())
      ..status = SessionStatus.signedIn;
    await tester.pumpWidget(SessionScope(
      session: session,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: VmTheme.build(VmMode.dark),
        home: HandwritingHubScreen(
          pageMode: (context) => HandwritingScreen(
            embedded: true,
            picker: (source) async => PickedImage(bytes: image, name: 'page.jpg'),
          ),
          picker: (source) async => XFile.fromData(image, name: 'letter.png'),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    return api;
  }

  testWidgets('page mode is the default and still reads a full page', (tester) async {
    final api = await pumpHub(tester);

    // The line reader is what opens first, not the letter panel.
    expect(find.text('اقرا اللي مكتوب بإيدك'), findsOneWidget);
    expect(find.text('حرف واحد'), findsOneWidget);

    await tester.tap(find.text('صوّر الورقة'));
    await tester.pumpAndSettle();
    expect(find.text('اقرا المكتوب'), findsOneWidget);

    await tester.tap(find.text('اقرا المكتوب'));
    await tester.pumpAndSettle();

    expect(api.handwritingCalls, 1, reason: 'page mode must call the line reader API');
    expect(api.letterCalls, 0);
    expect(find.textContaining('اشتري لبن وخبز'), findsWidgets);
  });

  testWidgets('letter mode sends one letter to the letter API', (tester) async {
    final api = await pumpHub(tester);

    await tester.tap(find.text('حرف واحد'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('صوّر حرف'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('اقرأ الحرف'));
    await tester.pumpAndSettle();

    expect(api.letterCalls, 1, reason: 'letter mode must call recognizeLetter');
    expect(api.handwritingCalls, 0, reason: 'letter mode must not touch the line reader');
    expect(find.textContaining('باء'), findsWidgets);
  });

  testWidgets('switching back to page mode keeps the line reader', (tester) async {
    await pumpHub(tester);

    await tester.tap(find.text('حرف واحد'));
    await tester.pumpAndSettle();
    expect(find.text('صوّر حرف'), findsOneWidget);

    await tester.tap(find.text('صفحة كاملة'));
    await tester.pumpAndSettle();
    expect(find.text('اقرا اللي مكتوب بإيدك'), findsOneWidget);
  });
}
