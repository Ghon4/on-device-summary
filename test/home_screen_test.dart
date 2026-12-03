import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/domain/note_category.dart';
import 'package:ondevice_ai/src/domain/summary_result.dart';
import 'package:ondevice_ai/src/providers.dart';
import 'package:ondevice_ai/src/summarizer/cloud_summarizer.dart';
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

Future<void> _drainMotion(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 400));
}

Finder _statusText(String text) {
  return find.descendant(
    of: find.byKey(const Key('path-status')),
    matching: find.text(text),
  );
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
    expect(
      tester
          .widget<TextField>(find.byKey(const Key('input-field')))
          .decoration
          ?.hintText,
      'Paste a note to summarize',
    );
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
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Summarizing'), findsOneWidget);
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
    expect(find.byKey(const Key('card-entrance')), findsOneWidget);
    await _drainMotion(tester);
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
    await _drainMotion(tester);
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
    expect(
      find.descendant(
        of: find.byKey(const Key('error-card')),
        matching: find.byKey(const Key('error-message')),
      ),
      findsOneWidget,
    );
    expect(find.text('The model could not answer.'), findsOneWidget);
    expect(find.byKey(const Key('result-card')), findsNothing);

    await tester.tap(find.byKey(const Key('retry-button')));
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('error-message')), findsNothing);
    expect(find.byKey(const Key('result-card')), findsOneWidget);
    expect(onDevice.callCount, 2);
    expect(onDevice.inputs, ['a note', 'a note']);
    await _drainMotion(tester);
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
    expect(
      find.descendant(
        of: find.byKey(const Key('error-card')),
        matching: find.byKey(const Key('retry-button')),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('internal detail'), findsNothing);
    expect(find.byKey(const Key('retry-button')), findsOneWidget);
    await _drainMotion(tester);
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
    expect(
      find.descendant(
        of: find.byKey(const Key('unavailable-card')),
        matching: find.byKey(const Key('unavailable-message')),
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('retry-button')), findsNothing);
    expect(find.byKey(const Key('error-message')), findsNothing);
    expect(find.byKey(const Key('result-card')), findsNothing);
    expect(onDevice.callCount, 0);
    expect(cloud.callCount, 0);
    await _drainMotion(tester);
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
    await _drainMotion(tester);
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
    await _drainMotion(tester);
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
    await _drainMotion(tester);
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
      expect(
        find.descendant(
          of: find.byKey(const Key('unavailable-card')),
          matching: find.text('Model not ready.'),
        ),
        findsOneWidget,
      );
      expect(find.byKey(const Key('retry-button')), findsNothing);
      await _drainMotion(tester);
    },
  );

  testWidgets('status chip says the summary runs on this phone', (
    tester,
  ) async {
    await _pump(tester);

    expect(_statusText('On this phone'), findsOneWidget);
    expect(
      _statusText('The summary runs here. The text never leaves this phone.'),
      findsOneWidget,
    );
  });

  testWidgets('status chip says cloud fallback once the switch is on', (
    tester,
  ) async {
    await _pump(tester, onDeviceSupported: false);

    await tester.tap(find.byType(Switch));
    await tester.pump();
    await tester.pump();

    expect(_statusText('Cloud fallback'), findsOneWidget);
    expect(
      _statusText('The summary is sent to Google\'s Gemini API.'),
      findsOneWidget,
    );
  });

  testWidgets('status chip says the device cannot run a summary', (
    tester,
  ) async {
    await _pump(tester, onDeviceSupported: false);

    expect(_statusText('Not available on this device'), findsOneWidget);
    expect(
      _statusText(
        'On-device is not available here, and cloud fallback is off.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('cloud row explains the switch and flips it', (tester) async {
    await _pump(tester);

    expect(find.text('Cloud fallback'), findsWidgets);
    expect(
      find.text(
        'Off: text never leaves this phone. On: text is sent to Google\'s Gemini API.',
      ),
      findsOneWidget,
    );
    expect(tester.widget<Switch>(find.byType(Switch)).value, isFalse);

    await tester.tap(find.byType(Switch));
    await tester.pump();

    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);
  });

  testWidgets('summarize gives light haptic feedback', (tester) async {
    final calls = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call);
        return null;
      },
    );
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      );
    });

    await _pump(tester);
    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump();

    expect(calls, hasLength(1));
    expect(calls.single.arguments, 'HapticFeedbackType.lightImpact');
    await _drainMotion(tester);
  });

  testWidgets('shows a Retrying note between a 503 and the next attempt', (
    tester,
  ) async {
    var calls = 0;
    final second = Completer<HttpReply>();
    final cloud = CloudSummarizer(
      apiKey: 'test-key-not-real',
      post: (url, headers, body) {
        calls++;
        if (calls == 1) {
          return Future.value(const HttpReply(503, 'unavailable'));
        }
        return second.future;
      },
    );
    await _pumpCloud(tester, cloud);

    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump();

    expect(find.text('Retrying'), findsOneWidget);
    expect(find.text('Summarizing'), findsOneWidget);
    expect(calls, 1);

    second.complete(
      HttpReply(200, _geminiBody('{"summary":"Ship it.","category":"work"}')),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.text('Retrying'), findsNothing);
    expect(find.byKey(const Key('result-card')), findsOneWidget);
    expect(find.text('Ship it.'), findsOneWidget);
    expect(calls, 2);
    await _drainMotion(tester);
  });

  testWidgets('a second 503 shows the error card after exactly two calls', (
    tester,
  ) async {
    var calls = 0;
    final cloud = CloudSummarizer(
      apiKey: 'test-key-not-real',
      post: (url, headers, body) async {
        calls++;
        return const HttpReply(503, 'unavailable');
      },
    );
    await _pumpCloud(tester, cloud);

    await _enterAndSummarize(tester, 'a note');
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.byKey(const Key('error-card')), findsOneWidget);
    expect(find.byKey(const Key('retry-button')), findsOneWidget);
    expect(find.textContaining('503'), findsOneWidget);
    expect(calls, 2);

    await tester.tap(find.byKey(const Key('retry-button')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();

    expect(find.byKey(const Key('error-card')), findsOneWidget);
    expect(calls, 4);
    await _drainMotion(tester);
  });

  testWidgets('a 429 or a 400 shows the error card after exactly one call', (
    tester,
  ) async {
    for (final status in [429, 400]) {
      var calls = 0;
      final cloud = CloudSummarizer(
        apiKey: 'test-key-not-real',
        post: (url, headers, body) async {
          calls++;
          return HttpReply(status, '{}');
        },
      );
      await _pumpCloud(tester, cloud);

      await _enterAndSummarize(tester, 'a note');
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(find.byKey(const Key('error-card')), findsOneWidget);
      expect(find.byKey(const Key('retry-button')), findsOneWidget);
      expect(find.text('Retrying'), findsNothing);
      expect(calls, 1, reason: 'status $status');
      await _drainMotion(tester);
    }
  });
}

String _geminiBody(String modelText) =>
    '{"candidates":[{"content":{"parts":[{"text":${jsonEncode(modelText)}}]}}]}';

Future<void> _pumpCloud(WidgetTester tester, CloudSummarizer cloud) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deviceCapabilityProvider.overrideWithValue(
          FakeDeviceCapability(onDeviceSupported: false),
        ),
        onDeviceSummarizerProvider.overrideWithValue(
          FakeSummarizer(onSummarize: (_) async => _ok),
        ),
        cloudSummarizerProvider.overrideWithValue(cloud),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ),
  );
  await tester.pump();
  final cloudSwitch = tester.widget<Switch>(find.byType(Switch));
  if (!cloudSwitch.value) {
    await tester.tap(find.byType(Switch));
    await tester.pump();
  }
}
