import '../domain/inference_path.dart';
import '../domain/on_device_status.dart';
import 'device_capability.dart';

/// The decision order. Only an `available` model runs on-device; every other
/// state falls through to the cloud opt-in, then to unsupported.
InferencePath choosePath(OnDeviceStatus status, {required bool cloudOptedIn}) {
  if (status == OnDeviceStatus.available) return InferencePath.onDevice;
  if (cloudOptedIn) return InferencePath.cloud;
  return InferencePath.unsupported;
}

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
    return choosePath(
      await _capability.onDeviceStatus(),
      cloudOptedIn: cloudOptedIn,
    );
  }
}
