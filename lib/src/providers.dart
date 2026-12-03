import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'capability/capability_service.dart';
import 'capability/device_capability.dart';
import 'capability/mlkit_device_capability.dart';
import 'domain/inference_path.dart';
import 'settings/fallback_settings.dart';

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
