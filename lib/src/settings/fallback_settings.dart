import 'package:flutter_riverpod/flutter_riverpod.dart';

/// In-memory cloud fallback switch. Starts off and is dropped on exit.
class FallbackSettings extends Notifier<bool> {
  @override
  bool build() => false;

  void setCloudOptedIn(bool value) {
    state = value;
  }
}

final fallbackSettingsProvider = NotifierProvider<FallbackSettings, bool>(
  FallbackSettings.new,
);
