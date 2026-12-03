import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'capability/capability_service.dart';
import 'capability/device_capability.dart';
import 'capability/mlkit_device_capability.dart';
import 'config/api_key.dart';
import 'domain/inference_path.dart';
import 'settings/fallback_settings.dart';
import 'summarizer/cloud_summarizer.dart';
import 'summarizer/io_http_post.dart';
import 'summarizer/on_device_summarizer.dart';
import 'summarizer/summarizer.dart';

final deviceCapabilityProvider = Provider<DeviceCapability>(
  (ref) => MlkitDeviceCapability(),
);

final capabilityServiceProvider = Provider<CapabilityService>(
  (ref) => DefaultCapabilityService(ref.watch(deviceCapabilityProvider)),
);

final selectedPathProvider = FutureProvider<InferencePath>((ref) {
  final service = ref.watch(capabilityServiceProvider);
  final cloudOptedIn = ref.watch(fallbackSettingsProvider);
  return service.select(cloudOptedIn: cloudOptedIn);
});

final onDeviceSummarizerProvider = Provider<Summarizer>(
  (ref) => OnDeviceSummarizer(),
);

/// The only way the app sends anything over the network.
final httpPostProvider = Provider<HttpPost>((ref) => ioHttpPost);

/// The no-network guard. The controller only reads this when the chosen path
/// is the cloud fallback, and this refuses to build while the switch is off,
/// so the on-device path never has a cloud summarizer, or a way to send,
/// within reach.
final cloudSummarizerProvider = Provider<Summarizer>((ref) {
  if (!ref.watch(fallbackSettingsProvider)) {
    throw const SummarizerUnavailableException(
      'Cloud fallback is off, so nothing is sent.',
    );
  }
  return CloudSummarizer(
    apiKey: geminiApiKey,
    post: ref.watch(httpPostProvider),
  );
});
