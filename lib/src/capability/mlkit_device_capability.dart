import 'device_capability.dart';

/// Reports on-device GenAI support.
///
/// ML Kit GenAI is not queried in this build, so support is reported
/// absent. The app then shows cloud fallback only if the switch is on,
/// and a clear message if it is off. It does not crash.
class MlkitDeviceCapability implements DeviceCapability {
  @override
  Future<bool> supportsOnDeviceGenAi() async => false;
}
