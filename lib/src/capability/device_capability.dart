/// Whether this device can run on-device GenAI.
abstract interface class DeviceCapability {
  Future<bool> supportsOnDeviceGenAi();
}
