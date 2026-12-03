import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override, ProviderException;
import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/capability/capability_service.dart';
import 'package:ondevice_ai/src/domain/inference_path.dart';
import 'package:ondevice_ai/src/domain/note_category.dart';
import 'package:ondevice_ai/src/domain/summary_result.dart';
import 'package:ondevice_ai/src/providers.dart';
import 'package:ondevice_ai/src/settings/fallback_settings.dart';
import 'package:ondevice_ai/src/summarizer/cloud_summarizer.dart';
import 'package:ondevice_ai/src/summarizer/summarizer.dart';
import 'package:ondevice_ai/src/summarizer/summary_controller.dart';
import 'package:ondevice_ai/src/summarizer/summary_state.dart';

import 'fakes/fake_device_capability.dart';
import 'fakes/fake_summarizer.dart';

const _ok = SummaryResult(
  summary: 'Ship the quarterly report by Friday.',
  category: NoteCategory.work,
);

/// Records every HTTP send and every time the cloud summarizer is created.
final class _Probe extends ProviderObserver {
  int posts = 0;
  int cloudBuilt = 0;

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    if (context.provider == cloudSummarizerProvider) cloudBuilt++;
  }
}

class _AlwaysCloud implements CapabilityService {
  @override
  Future<InferencePath> select({required bool cloudOptedIn}) async =>
      InferencePath.cloud;
}

ProviderContainer _container(
  _Probe probe, {
  required bool onDeviceSupported,
  FakeSummarizer? onDevice,
  List<Override> extra = const [],
}) {
  final container = ProviderContainer(
    observers: [probe],
    overrides: [
      ...extra,
      deviceCapabilityProvider.overrideWithValue(
        FakeDeviceCapability(onDeviceSupported: onDeviceSupported),
      ),
      onDeviceSummarizerProvider.overrideWithValue(
        onDevice ?? FakeSummarizer(onSummarize: (_) async => _ok),
      ),
      httpPostProvider.overrideWithValue((url, headers, body) async {
        probe.posts++;
        return HttpReply(
          200,
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': '{"summary": "A summary.", "category": "work"}'},
                  ],
                },
              },
            ],
          }),
        );
      }),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('cloud summarizer guard', () {
    test('cannot be built while the toggle is off', () {
      final container = _container(_Probe(), onDeviceSupported: true);

      expect(
        () => container.read(cloudSummarizerProvider),
        throwsA(
          isA<ProviderException>().having(
            (e) => e.exception,
            'cause',
            isA<SummarizerUnavailableException>(),
          ),
        ),
      );
    });

    test(
      'a cloud choice with the toggle off shows unavailable, not an error',
      () async {
        final probe = _Probe();
        // Stands in for the switch going off after the path was chosen.
        final container = _container(
          probe,
          onDeviceSupported: false,
          extra: [capabilityServiceProvider.overrideWithValue(_AlwaysCloud())],
        );

        await container
            .read(summaryControllerProvider.notifier)
            .summarize('a note');

        expect(
          container.read(summaryControllerProvider),
          isA<SummaryUnavailable>(),
        );
        expect(probe.posts, 0);
      },
    );

    test('can be built once the toggle is on', () {
      final container = _container(_Probe(), onDeviceSupported: true);
      container.read(fallbackSettingsProvider.notifier).setCloudOptedIn(true);

      expect(container.read(cloudSummarizerProvider), isA<CloudSummarizer>());
    });
  });

  group('no network on the on-device path', () {
    test(
      'toggle off: runs on-device, never builds the cloud summarizer',
      () async {
        final probe = _Probe();
        final onDevice = FakeSummarizer(onSummarize: (_) async => _ok);
        final container = _container(
          probe,
          onDeviceSupported: true,
          onDevice: onDevice,
        );

        await container
            .read(summaryControllerProvider.notifier)
            .summarize('a note');

        expect(
          container.read(summaryControllerProvider),
          isA<SummarySuccess>(),
        );
        expect(onDevice.callCount, 1);
        expect(probe.cloudBuilt, 0);
        expect(probe.posts, 0);
      },
    );

    test('toggle on but on-device works: still no cloud summarizer', () async {
      final probe = _Probe();
      final onDevice = FakeSummarizer(onSummarize: (_) async => _ok);
      final container = _container(
        probe,
        onDeviceSupported: true,
        onDevice: onDevice,
      );
      container.read(fallbackSettingsProvider.notifier).setCloudOptedIn(true);

      await container
          .read(summaryControllerProvider.notifier)
          .summarize('a note');

      expect(onDevice.callCount, 1);
      expect(probe.cloudBuilt, 0);
      expect(probe.posts, 0);
    });

    test(
      'unsupported phone, toggle off: unavailable, nothing built or sent',
      () async {
        final probe = _Probe();
        final container = _container(probe, onDeviceSupported: false);

        await container
            .read(summaryControllerProvider.notifier)
            .summarize('a note');

        expect(
          container.read(summaryControllerProvider),
          isA<SummaryUnavailable>(),
        );
        expect(probe.cloudBuilt, 0);
        expect(probe.posts, 0);
      },
    );

    test(
      'toggle switched on then off: unavailable, nothing built or sent',
      () async {
        final probe = _Probe();
        final container = _container(probe, onDeviceSupported: false);
        final settings = container.read(fallbackSettingsProvider.notifier);
        settings.setCloudOptedIn(true);
        settings.setCloudOptedIn(false);

        await container
            .read(summaryControllerProvider.notifier)
            .summarize('a note');

        expect(
          container.read(summaryControllerProvider),
          isA<SummaryUnavailable>(),
        );
        expect(probe.cloudBuilt, 0);
        expect(probe.posts, 0);
      },
    );
  });

  test(
    'unsupported phone, toggle on, no key: unavailable, nothing sent',
    () async {
      final probe = _Probe();
      final container = _container(probe, onDeviceSupported: false);
      container.read(fallbackSettingsProvider.notifier).setCloudOptedIn(true);

      await container
          .read(summaryControllerProvider.notifier)
          .summarize('a note');

      // No key is compiled into the test run, so the cloud summarizer reports
      // itself unavailable before it would send anything.
      expect(probe.cloudBuilt, 1);
      expect(
        container.read(summaryControllerProvider),
        isA<SummaryUnavailable>(),
      );
      expect(probe.posts, 0);
    },
  );
}
