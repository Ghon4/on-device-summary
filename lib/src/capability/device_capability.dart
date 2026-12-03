import '../domain/on_device_status.dart';

/// The model download did not finish.
class ModelDownloadException implements Exception {
  const ModelDownloadException(this.message);

  final String message;

  @override
  String toString() => 'ModelDownloadException: $message';
}

/// What this device can do with on-device GenAI.
abstract interface class DeviceCapability {
  /// Current state of the on-device model.
  Future<OnDeviceStatus> onDeviceStatus();

  /// Whether the phone has a connection a download could use.
  Future<bool> isOnline();

  /// Starts the one-time system download of the model and completes when it
  /// has finished. [onProgress] gets a fraction from 0 to 1, or null when the
  /// size is not known yet. Throws [ModelDownloadException] on failure.
  Future<void> downloadModel({void Function(double? fraction)? onProgress});
}
