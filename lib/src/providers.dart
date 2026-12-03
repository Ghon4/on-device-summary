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

/// Building this does not call anything. The controller only reads it when
/// the chosen path is the cloud fallback.
final cloudSummarizerProvider = Provider<Summarizer>(
  (ref) => CloudSummarizer(apiKey: geminiApiKey, post: ioHttpPost),
);
