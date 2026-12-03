import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/capability/device_capability.dart';
import 'package:ondevice_ai/src/capability/mlkit_device_capability.dart';
import 'package:ondevice_ai/src/domain/on_device_status.dart';
import 'package:ondevice_ai/src/summarizer/on_device_summarizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel(onDeviceChannelName);
  final messenger = TestWidgetsFlutterBinding.instance.defaultBinaryMessenger;

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  void mock(Future<Object?> Function(MethodCall call) handler) {
    messenger.setMockMethodCallHandler(channel, handler);
  }

  group('status', () {
    test('asks the platform side for the feature status', () async {
      MethodCall? seen;
      mock((call) async {
        seen = call;
        return 'available';
      });

      await MlkitDeviceCapability().onDeviceStatus();

      expect(seen?.method, 'status');
    });

    test('surfaces all four states', () async {
      const expected = {
        'available': OnDeviceStatus.available,
        'downloadable': OnDeviceStatus.downloadable,
        'downloading': OnDeviceStatus.downloading,
        'unavailable': OnDeviceStatus.unavailable,
      };
      for (final entry in expected.entries) {
        mock((call) async => entry.key);

        expect(
          await MlkitDeviceCapability().onDeviceStatus(),
          entry.value,
          reason: entry.key,
        );
      }
    });

    test('an unknown or malformed reply is unavailable', () async {
      for (final reply in <Object?>[
        'banana',
        null,
        42,
        {'a': 1},
      ]) {
        mock((call) async => reply);

        expect(
          await MlkitDeviceCapability().onDeviceStatus(),
          OnDeviceStatus.unavailable,
          reason: '$reply',
        );
      }
    });

    test('a platform error is unavailable and does not throw', () async {
      mock((call) async => throw PlatformException(code: 'boom'));

      expect(
        await MlkitDeviceCapability().onDeviceStatus(),
        OnDeviceStatus.unavailable,
      );
    });

    test('no platform handler (desktop, tests) is unavailable', () async {
      expect(
        await MlkitDeviceCapability().onDeviceStatus(),
        OnDeviceStatus.unavailable,
      );
    });
  });

  group('connection', () {
    test('asks the platform side whether the phone is online', () async {
      MethodCall? seen;
      mock((call) async {
        seen = call;
        return false;
      });

      expect(await MlkitDeviceCapability().isOnline(), isFalse);
      expect(seen?.method, 'online');
    });

    test('reports online when the platform says so', () async {
      mock((call) async => true);

      expect(await MlkitDeviceCapability().isOnline(), isTrue);
    });

    test('an unreadable answer does not block a download attempt', () async {
      mock((call) async => throw PlatformException(code: 'boom'));

      expect(await MlkitDeviceCapability().isOnline(), isTrue);
    });
  });

  group('download', () {
    test('calls the platform download method once', () async {
      final calls = <String>[];
      mock((call) async {
        calls.add(call.method);
        return null;
      });

      await MlkitDeviceCapability().downloadModel();

      expect(calls, ['download']);
    });

    test('forwards progress sent from the platform side', () async {
      mock((call) async {
        for (final fraction in [0.25, 0.75]) {
          await messenger.handlePlatformMessage(
            onDeviceChannelName,
            const StandardMethodCodec().encodeMethodCall(
              MethodCall('downloadProgress', fraction),
            ),
            (_) {},
          );
        }
        return null;
      });
      final seen = <double?>[];

      await MlkitDeviceCapability().downloadModel(onProgress: seen.add);

      expect(seen, [0.25, 0.75]);
    });

    test('a platform failure becomes a download exception', () async {
      mock((call) async => throw PlatformException(code: 'download_failed'));

      expect(
        MlkitDeviceCapability().downloadModel(),
        throwsA(isA<ModelDownloadException>()),
      );
    });

    test('no platform handler becomes a download exception', () async {
      expect(
        MlkitDeviceCapability().downloadModel(),
        throwsA(isA<ModelDownloadException>()),
      );
    });
  });
}
