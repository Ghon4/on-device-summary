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
    test('on-device path names the on-device decision', () {
      expect(pathMessage(InferencePath.onDevice), 'path: on-device');
    });

    test('cloud path names the cloud fallback', () {
      expect(pathMessage(InferencePath.cloud), 'path: cloud fallback');
    });

    test('unsupported path explains that nothing will run', () {
      expect(
        pathMessage(InferencePath.unsupported),
        'path: unsupported. On-device GenAI is not available on this device, '
        'and cloud fallback is off.',
      );
    });
  });
}
