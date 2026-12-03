import 'package:flutter/services.dart';

import '../summarizer/on_device_summarizer.dart';
import 'device_capability.dart';

/// Reports whether ML Kit GenAI can run on this device right now.
///
/// Asks the platform side for the status of both features the app needs
/// (summarization and the prompt model used for the category). Only
/// `available` counts as support. A model that still has to be downloaded,
/// is downloading, or is not offered on this phone is reported as not
/// supported, so the app falls back to the cloud opt-in or the plain
/// unavailable message instead of failing mid-run. Any error, and the
/// absence of platform code (desktop, tests), also means not supported.
class MlkitDeviceCapability implements DeviceCapability {
  MlkitDeviceCapability({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(onDeviceChannelName);

  final MethodChannel _channel;

  @override
  Future<bool> supportsOnDeviceGenAi() async {
    try {
      final status = await _channel.invokeMethod<Object?>('status');
      return status == 'available';
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
