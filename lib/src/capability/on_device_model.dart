import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/inference_path.dart';
import '../domain/on_device_status.dart';
import '../providers.dart';
import '../settings/fallback_settings.dart';
import 'capability_service.dart';
import 'device_capability.dart';

/// How often the status is read while a download is in progress.
const statusPollInterval = Duration(seconds: 2);

/// State of the one-tap model download.
sealed class ModelDownloadState {
  const ModelDownloadState();
}

/// Nothing started.
class DownloadIdle extends ModelDownloadState {
  const DownloadIdle();
}

/// The phone has no connection, so nothing was started.
class DownloadOffline extends ModelDownloadState {
  const DownloadOffline();
}

/// A download started here is running. [fraction] is null until the size is
/// known.
class DownloadRunning extends ModelDownloadState {
  const DownloadRunning([this.fraction]);

  final double? fraction;
}

/// The download finished.
class DownloadDone extends ModelDownloadState {
  const DownloadDone();
}

/// The download did not finish. Only a tap on retry starts another.
class DownloadFailed extends ModelDownloadState {
  const DownloadFailed(this.message);

  final String message;
}

const _genericDownloadFailure =
    'The download did not finish. Check your connection and try again.';

/// Starts the model download on a tap, one attempt at a time.
class ModelDownloadController extends Notifier<ModelDownloadState> {
  @override
  ModelDownloadState build() => const DownloadIdle();

  /// Re-reads the connection so the card can say so before a tap.
  Future<void> checkConnection() async {
    if (state is DownloadRunning) return;
    final online = await ref.read(deviceCapabilityProvider).isOnline();
    if (!ref.mounted || state is DownloadRunning) return;
    state = online ? const DownloadIdle() : const DownloadOffline();
  }

  Future<void> start() async {
    if (state is DownloadRunning) return;
    final capability = ref.read(deviceCapabilityProvider);
    if (!await capability.isOnline()) {
      if (ref.mounted) state = const DownloadOffline();
      return;
    }
    if (!ref.mounted) return;
    state = const DownloadRunning();
    _refreshStatus();

    ModelDownloadState next = const DownloadDone();
    try {
      await capability.downloadModel(
        onProgress: (fraction) {
          if (ref.mounted && state is DownloadRunning) {
            state = DownloadRunning(fraction);
          }
        },
      );
    } on ModelDownloadException {
      next = const DownloadFailed(_genericDownloadFailure);
    } catch (_) {
      next = const DownloadFailed(_genericDownloadFailure);
    }
    if (!ref.mounted) return;
    // Read the new status first so the card never shows done next to a
    // banner that still says the model is missing.
    await ref.read(onDeviceStatusProvider.notifier).refresh();
    if (!ref.mounted) return;
    state = next;
  }

  void _refreshStatus() {
    unawaited(ref.read(onDeviceStatusProvider.notifier).refresh());
  }
}

final modelDownloadProvider =
    NotifierProvider<ModelDownloadController, ModelDownloadState>(
      ModelDownloadController.new,
    );

/// The four-state status of the on-device model.
///
/// While the screen that watches it is alive and in the foreground, it reads
/// the status again every [statusPollInterval] as long as the model is
/// downloading or a download started here is running. Otherwise it does not
/// poll. It stops when the last listener goes away.
class OnDeviceStatusController extends AsyncNotifier<OnDeviceStatus> {
  Timer? _timer;
  bool _active = true;

  @override
  Future<OnDeviceStatus> build() async {
    ref.onDispose(() => _timer?.cancel());
    final status = await ref.read(deviceCapabilityProvider).onDeviceStatus();
    _schedule(status);
    return status;
  }

  Future<void> refresh() async {
    final status = await ref.read(deviceCapabilityProvider).onDeviceStatus();
    if (!ref.mounted) return;
    state = AsyncData(status);
    _schedule(status);
  }

  /// Stops polling while the app is in the background.
  void pause() {
    _active = false;
    _timer?.cancel();
  }

  /// Reads the status again and carries on polling if needed.
  Future<void> resume() {
    _active = true;
    return refresh();
  }

  void _schedule(OnDeviceStatus status) {
    _timer?.cancel();
    if (!_active || !ref.mounted) return;
    final downloadRunning = ref.read(modelDownloadProvider) is DownloadRunning;
    if (status == OnDeviceStatus.downloading || downloadRunning) {
      _timer = Timer(statusPollInterval, refresh);
    }
  }
}

final onDeviceStatusProvider =
    AsyncNotifierProvider.autoDispose<OnDeviceStatusController, OnDeviceStatus>(
      OnDeviceStatusController.new,
    );

/// Where a summary would run right now, for the status banner.
final selectedPathProvider = Provider.autoDispose<AsyncValue<InferencePath>>((
  ref,
) {
  final status = ref.watch(onDeviceStatusProvider);
  final cloudOptedIn = ref.watch(fallbackSettingsProvider);
  return status.whenData(
    (value) => choosePath(value, cloudOptedIn: cloudOptedIn),
  );
});
