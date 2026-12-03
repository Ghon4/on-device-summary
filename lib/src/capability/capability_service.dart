import '../domain/inference_path.dart';
import 'device_capability.dart';

/// Picks on-device, cloud fallback, or unsupported.
abstract interface class CapabilityService {
  Future<InferencePath> select({required bool cloudOptedIn});
}

/// Uses a [DeviceCapability] probe, then the cloud opt-in flag.
class DefaultCapabilityService implements CapabilityService {
  DefaultCapabilityService(this._capability);

  final DeviceCapability _capability;

  @override
  Future<InferencePath> select({required bool cloudOptedIn}) async {
    if (await _capability.supportsOnDeviceGenAi()) {
      return InferencePath.onDevice;
    }
    if (cloudOptedIn) {
      return InferencePath.cloud;
    }
    return InferencePath.unsupported;
  }
}
