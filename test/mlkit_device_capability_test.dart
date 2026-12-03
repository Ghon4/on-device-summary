import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/capability/mlkit_device_capability.dart';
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

  test('asks the platform side for the feature status', () async {
    MethodCall? seen;
    mock((call) async {
      seen = call;
      return 'available';
    });

    await MlkitDeviceCapability().supportsOnDeviceGenAi();

    expect(seen?.method, 'status');
  });

  test('reports support only when the feature is available', () async {
    mock((call) async => 'available');

    expect(await MlkitDeviceCapability().supportsOnDeviceGenAi(), isTrue);
  });

  test(
    'does not report support while the model is missing or loading',
    () async {
      for (final status in ['unavailable', 'downloadable', 'downloading']) {
        mock((call) async => status);

        expect(
          await MlkitDeviceCapability().supportsOnDeviceGenAi(),
          isFalse,
          reason: status,
        );
      }
    },
  );

  test('an unknown or malformed reply is not support', () async {
    for (final reply in <Object?>[
      'banana',
      null,
      42,
      {'a': 1},
    ]) {
      mock((call) async => reply);

      expect(
        await MlkitDeviceCapability().supportsOnDeviceGenAi(),
        isFalse,
        reason: '$reply',
      );
    }
  });

  test('a platform error is not support and does not throw', () async {
    mock((call) async => throw PlatformException(code: 'boom'));

    expect(await MlkitDeviceCapability().supportsOnDeviceGenAi(), isFalse);
  });

  test('no platform handler (desktop, tests) is not support', () async {
    expect(await MlkitDeviceCapability().supportsOnDeviceGenAi(), isFalse);
  });
}
