import 'package:ondevice_ai/src/capability/device_capability.dart';
import 'package:ondevice_ai/src/domain/on_device_status.dart';

/// Test double for the on-device GenAI probe.
///
/// Pass [onDeviceSupported] for the two-state case, or [status] to pick one
/// of the four states directly.
class FakeDeviceCapability implements DeviceCapability {
  FakeDeviceCapability({
    bool onDeviceSupported = false,
    OnDeviceStatus? status,
    this.online = true,
  }) : status =
           status ??
           (onDeviceSupported
               ? OnDeviceStatus.available
               : OnDeviceStatus.unavailable);

  final OnDeviceStatus status;
  final bool online;

  @override
  Future<OnDeviceStatus> onDeviceStatus() async => status;

  @override
  Future<bool> isOnline() async => online;

  @override
  Future<void> downloadModel({
    void Function(double? fraction)? onProgress,
  }) async {}
}
