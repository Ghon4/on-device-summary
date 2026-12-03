import 'package:flutter/services.dart';

import '../domain/on_device_status.dart';
import '../summarizer/on_device_summarizer.dart';
import 'device_capability.dart';

/// Reads and prepares ML Kit GenAI on this device.
///
/// Asks the platform side for the status of both features the app needs
/// (summarization and the prompt model used for the category) and reports
/// one of four states. Any error, and the absence of platform code (desktop,
/// tests), reads as `unavailable`.
///
/// The download is done by the system through ML Kit. This class only asks
/// the platform side to start it and listens for progress; it opens no
/// network connection of its own.
class MlkitDeviceCapability implements DeviceCapability {
  MlkitDeviceCapability({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(onDeviceChannelName);

  final MethodChannel _channel;

  @override
  Future<OnDeviceStatus> onDeviceStatus() async {
    try {
      return OnDeviceStatus.parse(
        await _channel.invokeMethod<Object?>('status'),
      );
    } on MissingPluginException {
      return OnDeviceStatus.unavailable;
    } on PlatformException {
      return OnDeviceStatus.unavailable;
    }
  }

  /// When the check cannot be answered the download is allowed to try, and
  /// reports its own failure.
  @override
  Future<bool> isOnline() async {
    try {
      final reply = await _channel.invokeMethod<Object?>('online');
      return reply is bool ? reply : true;
    } on MissingPluginException {
      return true;
    } on PlatformException {
      return true;
    }
  }

  @override
  Future<void> downloadModel({
    void Function(double? fraction)? onProgress,
  }) async {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'downloadProgress') {
        final value = call.arguments;
        onProgress?.call(
          value is num ? value.toDouble().clamp(0.0, 1.0) : null,
        );
      }
      return null;
    });
    try {
      await _channel.invokeMethod<Object?>('download');
    } on MissingPluginException {
      throw const ModelDownloadException(
        'The model download is not available in this build.',
      );
    } on PlatformException {
      throw const ModelDownloadException('The model download did not finish.');
    } finally {
      _channel.setMethodCallHandler(null);
    }
  }
}
