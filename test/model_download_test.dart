import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/capability/mlkit_device_capability.dart';
import 'package:ondevice_ai/src/domain/note_category.dart';
import 'package:ondevice_ai/src/domain/summary_result.dart';
import 'package:ondevice_ai/src/providers.dart';
import 'package:ondevice_ai/src/summarizer/on_device_summarizer.dart';
import 'package:ondevice_ai/src/ui/home_screen.dart';

import 'fakes/fake_summarizer.dart';

const _ok = SummaryResult(
  summary: 'Ship the quarterly report by Friday.',
  category: NoteCategory.work,
);

/// Stands in for the Kotlin side of the `ondevice_ai/genai` channel.
class _Platform {
  _Platform({this.status = 'downloadable', this.online = true});

  String status;
  bool online;
  int statusCalls = 0;
  int downloads = 0;
  Completer<void>? gate;
  Object? downloadError;

  Future<Object?> handle(MethodCall call) async {
    switch (call.method) {
      case 'status':
        statusCalls++;
        return status;
      case 'online':
        return online;
      case 'download':
        downloads++;
        if (gate != null) await gate!.future;
        if (downloadError != null) throw downloadError!;
        return null;
    }
    throw MissingPluginException();
  }
}

final _messenger =
    TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

Future<FakeSummarizer> _pump(
  WidgetTester tester,
  _Platform platform, {
  bool settle = true,
}) async {
  _messenger.setMockMethodCallHandler(
    const MethodChannel(onDeviceChannelName),
    platform.handle,
  );
  addTearDown(
    () => _messenger.setMockMethodCallHandler(
      const MethodChannel(onDeviceChannelName),
      null,
    ),
  );
  // Tall enough that the card and the Summarize button are both on screen.
  tester.view.physicalSize = const Size(800, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final onDevice = FakeSummarizer(onSummarize: (_) async => _ok);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        deviceCapabilityProvider.overrideWithValue(MlkitDeviceCapability()),
        onDeviceSummarizerProvider.overrideWithValue(onDevice),
      ],
      child: const MaterialApp(home: HomeScreen()),
    ),
  );
  if (settle) await _settle(tester);
  return onDevice;
}

Finder _inBanner(String text) => find.descendant(
  of: find.byKey(const Key('path-status')),
  matching: find.text(text),
);

Finder _card = find.byKey(const Key('download-card'));
Finder _downloadButton = find.byKey(const Key('download-button'));

bool _summarizeEnabled(WidgetTester tester) =>
    tester
        .widget<FilledButton>(find.byKey(const Key('summarize-button')))
        .onPressed !=
    null;

Future<void> _type(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('input-field')), 'a note');
  await tester.pump();
}

Future<void> _sendProgress(double fraction) {
  return _messenger.handlePlatformMessage(
    onDeviceChannelName,
    const StandardMethodCodec().encodeMethodCall(
      MethodCall('downloadProgress', fraction),
    ),
    (_) {},
  );
}

void main() {
  group('downloadable', () {
    testWidgets('offers the download card and a button', (tester) async {
      await _pump(tester, _Platform(status: 'downloadable'));

      expect(_card, findsOneWidget);
      expect(find.text('Download the on-device model'), findsOneWidget);
      expect(find.textContaining('large one-time download'), findsOneWidget);
      expect(find.textContaining('connection'), findsWidgets);
      expect(_downloadButton, findsOneWidget);
      expect(_inBanner('Model not downloaded yet'), findsOneWidget);
      expect(_inBanner('Not available on this device'), findsNothing);
    });

    testWidgets('tapping the button calls the channel download once', (
      tester,
    ) async {
      final platform = _Platform()..gate = Completer<void>();
      await _pump(tester, platform);

      await tester.tap(_downloadButton);
      await _settle(tester);

      expect(platform.downloads, 1);
      expect(_downloadButton, findsNothing);
    });

    testWidgets('summarize stays behind the guard, not the card', (
      tester,
    ) async {
      final onDevice = await _pump(tester, _Platform());

      await _type(tester);
      await tester.tap(find.byKey(const Key('summarize-button')));
      await _settle(tester);

      expect(onDevice.callCount, 0);
      expect(find.byKey(const Key('unavailable-message')), findsOneWidget);
    });
  });

  group('downloading', () {
    testWidgets(
      'a download started here shows progress and disables Summarize',
      (tester) async {
        final platform = _Platform()..gate = Completer<void>();
        await _pump(tester, platform);
        await _type(tester);
        expect(_summarizeEnabled(tester), isTrue);

        await tester.tap(_downloadButton);
        platform.status = 'downloading';
        await _settle(tester);

        expect(find.byKey(const Key('download-progress')), findsOneWidget);
        expect(find.text('Downloading the model'), findsWidgets);
        expect(_summarizeEnabled(tester), isFalse);
      },
    );

    testWidgets('platform progress fills the bar', (tester) async {
      final platform = _Platform()..gate = Completer<void>();
      await _pump(tester, platform);

      await tester.tap(_downloadButton);
      await _settle(tester);
      await _sendProgress(0.5);
      await tester.pump();

      final bar = tester.widget<LinearProgressIndicator>(
        find.byKey(const Key('download-progress')),
      );
      expect(bar.value, 0.5);
      expect(find.text('50%'), findsOneWidget);
    });

    testWidgets('a download the system started shows progress too', (
      tester,
    ) async {
      final platform = _Platform(status: 'downloading');
      await _pump(tester, platform);
      await _type(tester);

      expect(_card, findsOneWidget);
      expect(find.byKey(const Key('download-progress')), findsOneWidget);
      expect(_downloadButton, findsNothing);
      expect(_summarizeEnabled(tester), isFalse);
      expect(_inBanner('Downloading the model'), findsOneWidget);
    });

    testWidgets('the banner flips to this phone by itself when it is ready', (
      tester,
    ) async {
      final platform = _Platform(status: 'downloading');
      await _pump(tester, platform);
      await _type(tester);
      expect(_inBanner('On this phone'), findsNothing);

      platform.status = 'available';
      await tester.pump(const Duration(seconds: 3));
      await _settle(tester);

      expect(_inBanner('On this phone'), findsOneWidget);
      expect(find.byKey(const Key('download-progress')), findsNothing);
      expect(_summarizeEnabled(tester), isTrue);
    });

    testWidgets('finishing the download flips the banner and shows done', (
      tester,
    ) async {
      final platform = _Platform()..gate = Completer<void>();
      await _pump(tester, platform);
      await _type(tester);

      await tester.tap(_downloadButton);
      await _settle(tester);
      platform.status = 'available';
      platform.gate!.complete();
      await _settle(tester);

      expect(_inBanner('On this phone'), findsOneWidget);
      expect(find.byKey(const Key('download-done')), findsOneWidget);
      expect(find.byKey(const Key('download-progress')), findsNothing);
      expect(_downloadButton, findsNothing);
      expect(_summarizeEnabled(tester), isTrue);
    });

    testWidgets('polling stops when the screen is gone', (tester) async {
      final platform = _Platform(status: 'downloading');
      await _pump(tester, platform);
      await tester.pump(const Duration(seconds: 3));
      await _settle(tester);
      expect(platform.statusCalls, greaterThan(1));

      await tester.pumpWidget(const SizedBox());
      final seen = platform.statusCalls;
      await tester.pump(const Duration(seconds: 30));

      expect(platform.statusCalls, seen);
    });

    testWidgets('polling pauses in the background and resumes', (tester) async {
      final platform = _Platform(status: 'downloading');
      await _pump(tester, platform);

      for (final s in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await _settle(tester);
      final seen = platform.statusCalls;
      await tester.pump(const Duration(seconds: 30));
      expect(platform.statusCalls, seen);

      for (final s in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(s);
      }
      await _settle(tester);
      expect(platform.statusCalls, greaterThan(seen));
    });
  });

  group('available', () {
    testWidgets('shows this phone and no card', (tester) async {
      await _pump(tester, _Platform(status: 'available'));

      expect(_inBanner('On this phone'), findsOneWidget);
      expect(_card, findsNothing);
    });
  });

  group('unavailable', () {
    testWidgets('keeps the old message and shows no card', (tester) async {
      await _pump(tester, _Platform(status: 'unavailable'));

      expect(_inBanner('Not available on this device'), findsOneWidget);
      expect(
        _inBanner(
          'On-device is not available here, and cloud fallback is off.',
        ),
        findsOneWidget,
      );
      expect(_card, findsNothing);
    });
  });

  group('offline', () {
    testWidgets('says so and does not start a download', (tester) async {
      final platform = _Platform(online: false);
      await _pump(tester, platform);

      expect(find.byKey(const Key('download-offline')), findsOneWidget);
      expect(find.textContaining('offline'), findsOneWidget);

      await tester.tap(_downloadButton);
      await _settle(tester);

      expect(platform.downloads, 0);
      expect(find.byKey(const Key('download-offline')), findsOneWidget);
    });

    testWidgets('a later tap starts once the connection is back', (
      tester,
    ) async {
      final platform = _Platform(online: false)..gate = Completer<void>();
      await _pump(tester, platform);

      platform.online = true;
      await tester.tap(_downloadButton);
      await _settle(tester);

      expect(platform.downloads, 1);
      expect(find.byKey(const Key('download-offline')), findsNothing);
    });
  });

  group('failure', () {
    testWidgets('shows an error with a retry, and never retries by itself', (
      tester,
    ) async {
      final platform = _Platform()
        ..downloadError = PlatformException(code: 'download_failed');
      await _pump(tester, platform);

      await tester.tap(_downloadButton);
      await _settle(tester);
      await tester.pump(const Duration(seconds: 60));

      expect(platform.downloads, 1);
      expect(find.byKey(const Key('download-error')), findsOneWidget);
      expect(find.byKey(const Key('download-retry-button')), findsOneWidget);
      expect(find.textContaining('PlatformException'), findsNothing);

      platform.downloadError = null;
      platform.status = 'available';
      await tester.tap(find.byKey(const Key('download-retry-button')));
      await _settle(tester);

      expect(platform.downloads, 2);
      expect(find.byKey(const Key('download-error')), findsNothing);
      expect(_inBanner('On this phone'), findsOneWidget);
    });
  });
}
