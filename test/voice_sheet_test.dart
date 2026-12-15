import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hekayat/data/content_repository.dart';
import 'package:hekayat/features/voices/voices_sheet.dart';
import 'package:hekayat/main.dart';

void main() {
  testWidgets('choosing the name works independently of playing a sample',
      (tester) async {
    tester.view.physicalSize = const Size(390, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    AppSettings.instance.setLang('en');
    AppSettings.instance.setVoice('karim');
    await tester.runAsync(ContentRepository.instance.load);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Builder(
      builder: (context) => TextButton(
          onPressed: () => showVoicesSheet(context),
          child: const Text('Open voices')),
    ))));
    await tester.tap(find.text('Open voices'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Play sample'), findsNWidgets(7));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Mariam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mariam'));
    await tester.pumpAndSettle();
    expect(AppSettings.instance.voiceId, 'mariam');
  });
}
