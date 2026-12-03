import 'package:flutter_test/flutter_test.dart';
import 'package:ondevice_ai/src/capability/capability_service.dart';
import 'package:ondevice_ai/src/domain/inference_path.dart';
import 'package:ondevice_ai/src/ui/path_message.dart';

import 'fakes/fake_device_capability.dart';

void main() {
  group('path selection', () {
    test(
      'selects on-device when GenAI is supported even if cloud is opted in',
      () async {
        final service = DefaultCapabilityService(
          FakeDeviceCapability(onDeviceSupported: true),
        );

        final path = await service.select(cloudOptedIn: true);

        expect(path, InferencePath.onDevice);
      },
    );

    test(
      'selects cloud fallback when unsupported and cloud is opted in',
      () async {
        final service = DefaultCapabilityService(
          FakeDeviceCapability(onDeviceSupported: false),
        );

        final path = await service.select(cloudOptedIn: true);

        expect(path, InferencePath.cloud);
      },
    );

    test(
      'selects unsupported when unsupported and cloud is opted out',
      () async {
        final service = DefaultCapabilityService(
          FakeDeviceCapability(onDeviceSupported: false),
        );

        final path = await service.select(cloudOptedIn: false);

        expect(path, InferencePath.unsupported);
      },
    );
  });

  group('path messages', () {
    test('on-device path names where the summary runs', () {
      expect(pathStatusTitle(InferencePath.onDevice), 'On this phone');
      expect(
        pathStatusDetail(InferencePath.onDevice),
        'The summary runs here. The text never leaves this phone.',
      );
    });

    test('cloud path names the cloud fallback', () {
      expect(pathStatusTitle(InferencePath.cloud), 'Cloud fallback');
      expect(
        pathStatusDetail(InferencePath.cloud),
        'The summary is sent to Google\'s Gemini API.',
      );
    });

    test('unsupported path explains that nothing will run', () {
      expect(
        pathStatusTitle(InferencePath.unsupported),
        'Not available on this device',
      );
      expect(
        pathStatusDetail(InferencePath.unsupported),
        'On-device is not available here, and cloud fallback is off.',
      );
    });
  });
}
