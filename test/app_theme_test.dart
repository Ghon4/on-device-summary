import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/app.dart';
import 'package:ondevice_ai/src/domain/note_category.dart';
import 'package:ondevice_ai/src/domain/summary_result.dart';
import 'package:ondevice_ai/src/providers.dart';
import 'package:ondevice_ai/src/ui/home_screen.dart';

import 'fakes/fake_device_capability.dart';
import 'fakes/fake_summarizer.dart';

Future<void> _pump(WidgetTester tester, Brightness brightness) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  tester.platformDispatcher.platformBrightnessTestValue = brightness;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  const result = SummaryResult(
    summary: 'A short summary.',
    category: NoteCategory.other,
  );
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deviceCapabilityProvider.overrideWithValue(
          FakeDeviceCapability(onDeviceSupported: true),
        ),
        onDeviceSummarizerProvider.overrideWithValue(
          FakeSummarizer(onSummarize: (_) async => result),
        ),
        cloudSummarizerProvider.overrideWithValue(
          FakeSummarizer(onSummarize: (_) async => result),
        ),
      ],
      child: const OnDeviceApp(),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('light mode follows a light system setting', (tester) async {
    await _pump(tester, Brightness.light);

    expect(
      Theme.of(tester.element(find.byType(HomeScreen))).brightness,
      Brightness.light,
    );
    expect(find.text('On this phone'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dark mode follows a dark system setting', (tester) async {
    await _pump(tester, Brightness.dark);

    expect(
      Theme.of(tester.element(find.byType(HomeScreen))).brightness,
      Brightness.dark,
    );
    expect(find.text('On this phone'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
