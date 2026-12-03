import 'package:ondevice_ai/src/capability/device_capability.dart';

/// Test double for the on-device GenAI probe.
class FakeDeviceCapability implements DeviceCapability {
  FakeDeviceCapability({required this.onDeviceSupported});

  final bool onDeviceSupported;

  @override
  Future<bool> supportsOnDeviceGenAi() async => onDeviceSupported;
}
