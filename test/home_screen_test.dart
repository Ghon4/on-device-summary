import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/domain/note_category.dart';
import 'package:ondevice_ai/src/domain/summary_result.dart';
import 'package:ondevice_ai/src/providers.dart';
import 'package:ondevice_ai/src/summarizer/summarizer.dart';
import 'package:ondevice_ai/src/ui/home_screen.dart';

import 'fakes/fake_device_capability.dart';
import 'fakes/fake_summarizer.dart';

const _ok = SummaryResult(
  summary: 'Ship the quarterly report by Friday.',
  category: NoteCategory.work,
);

Future<void> _pump(
  WidgetTester tester, {
  bool onDeviceSupported = true,
  FakeSummarizer? onDevice,
  FakeSummarizer? cloud,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deviceCapabilityProvider.overrideWithValue(
          FakeDeviceCapability(onDeviceSupported: onDeviceSupported),
        ),
        onDeviceSummarizerProvider.overrideWithValue(
          onDevice ?? FakeSummarizer(onSummarize: (_) async => _ok),
        ),
        cloudSummarizerProvider.overrideWithValue(
          cloud ?? FakeSummarizer(onSummarize: (_) async => _ok),
        ),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ),
  );
  await tester.pump();
}

Future<void> _enterAndSummarize(WidgetTester tester, String text) async {
  await tester.enterText(find.byKey(const Key('input-field')), text);
  await tester.pump();
  await tester.tap(find.byKey(const Key('summarize-button')));
}

void main() {
  testWidgets('starts idle with the button disabled until there is text', (
    tester,
  ) async {
    await _pump(tester);

    final button = tester.widget<FilledButton>(
      find.byKey(const Key('summarize-button')),
    );
    expect(button.onPressed, isNull);
    expect(find.byKey(const Key('result-card')), findsNothing);
    expect(find.byKey(const Key('loading')), findsNothing);

    await tester.enterText(find.byKey(const Key('input-field')), 'a note');
    await tester.pump();

    final enabled = tester.widget<FilledButton>(
      find.byKey(const Key('summarize-button')),
    );
    expect(enabled.onPressed, isNotNull);
  });

  testWidgets('whitespace only input keeps the button disabled', (
    tester,
  ) async {
    await _pump(tester);

    await tester.enterText(find.byKey(const Key('input-field')), '   ');
    await tester.pump();

    final button = tester.widget<FilledButton>(
      find.byKey(const Key('summarize-button')),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('shows a loading state while the summarizer runs', (
    tester,
  ) async {
    final completer = Completer<SummaryResult>();
    final onDevice = FakeSummarizer(onSummarize: (_) => completer.future);
    await _pump(tester, onDevice: onDevice);

    await _enterAndSummarize(tester, 'a note');
    await tester.pump();

    expect(find.byKey(const Key('loading')), findsOneWidget);
    expect(find.byKey(const Key('result-card')), findsNothing);
    final button = tester.widget<FilledButton>(
      find.byKey(const Key('summarize-button')),
    );
    expect(button.onPressed, isNull);

    completer.complete(_ok);
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('loading')), findsNothing);
    expect(find.byKey(const Key('result-card')), findsOneWidget);
  });

  testWidgets('shows the summary and a category chip on success', (
    tester,
  ) async {
    final onDevice = FakeSummarizer(onSummarize: (_) async => _ok);
    await _pump(tester, onDevice: onDevice);

    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('result-card')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('result-card')),
        matching: find.text('Ship the quarterly report by Friday.'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('category-chip')),
        matching: find.text('work'),
      ),
      findsOneWidget,
    );
    expect(onDevice.inputs, ['a note']);
  });

  testWidgets('shows an error with a retry that runs again', (tester) async {
    var attempt = 0;
    final onDevice = FakeSummarizer(
      onSummarize: (_) async {
        attempt++;
        if (attempt == 1) {
          throw const SummarizerException('The model could not answer.');
        }
        return _ok;
      },
    );
    await _pump(tester, onDevice: onDevice);

    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('error-message')), findsOneWidget);
    expect(find.text('The model could not answer.'), findsOneWidget);
    expect(find.byKey(const Key('result-card')), findsNothing);

    await tester.tap(find.byKey(const Key('retry-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('error-message')), findsNothing);
    expect(find.byKey(const Key('result-card')), findsOneWidget);
    expect(onDevice.callCount, 2);
    expect(onDevice.inputs, ['a note', 'a note']);
  });

  testWidgets('an unexpected exception is shown as an error, not a crash', (
    tester,
  ) async {
    final onDevice = FakeSummarizer(
      onSummarize: (_) async => throw StateError('internal detail'),
    );
    await _pump(tester, onDevice: onDevice);

    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('error-message')), findsOneWidget);
    expect(find.textContaining('internal detail'), findsNothing);
    expect(find.byKey(const Key('retry-button')), findsOneWidget);
  });

  testWidgets('shows a plain unavailable message when no path exists', (
    tester,
  ) async {
    final onDevice = FakeSummarizer(onSummarize: (_) async => _ok);
    final cloud = FakeSummarizer(onSummarize: (_) async => _ok);
    await _pump(
      tester,
      onDeviceSupported: false,
      onDevice: onDevice,
      cloud: cloud,
    );

    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('unavailable-message')), findsOneWidget);
    expect(find.byKey(const Key('error-message')), findsNothing);
    expect(find.byKey(const Key('result-card')), findsNothing);
    expect(onDevice.callCount, 0);
    expect(cloud.callCount, 0);
  });

  testWidgets('cloud summarizer is never called while the toggle is off', (
    tester,
  ) async {
    final onDevice = FakeSummarizer(onSummarize: (_) async => _ok);
    final cloud = FakeSummarizer(onSummarize: (_) async => _ok);
    await _pump(
      tester,
      onDeviceSupported: false,
      onDevice: onDevice,
      cloud: cloud,
    );

    // Several attempts, none of which may reach the cloud.
    for (var i = 0; i < 3; i++) {
      await _enterAndSummarize(tester, 'a note $i');
      await tester.pump();
      await tester.pump();
    }

    expect(cloud.callCount, 0);
    expect(onDevice.callCount, 0);
  });

  testWidgets('cloud summarizer runs once the toggle is on', (tester) async {
    final cloud = FakeSummarizer(onSummarize: (_) async => _ok);
    await _pump(tester, onDeviceSupported: false, cloud: cloud);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump();

    expect(cloud.callCount, 1);
    expect(find.byKey(const Key('result-card')), findsOneWidget);
  });

  testWidgets('cloud is skipped when on-device works, even with toggle on', (
    tester,
  ) async {
    final onDevice = FakeSummarizer(onSummarize: (_) async => _ok);
    final cloud = FakeSummarizer(onSummarize: (_) async => _ok);
    await _pump(tester, onDevice: onDevice, cloud: cloud);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump();

    expect(onDevice.callCount, 1);
    expect(cloud.callCount, 0);
  });

  testWidgets(
    'a summarizer that reports itself unavailable shows the message',
    (tester) async {
      final onDevice = FakeSummarizer(
        onSummarize: (_) async =>
            throw const SummarizerUnavailableException('Model not ready.'),
      );
      await _pump(tester, onDevice: onDevice);

      await _enterAndSummarize(tester, 'a note');
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('unavailable-message')), findsOneWidget);
      expect(find.text('Model not ready.'), findsOneWidget);
    },
  );
}
