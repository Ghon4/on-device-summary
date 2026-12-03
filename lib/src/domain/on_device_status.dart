/// Where the on-device model stands on this phone.
///
/// Both ML Kit GenAI features the app needs are folded into one value.
enum OnDeviceStatus {
  /// Ready to run.
  available,

  /// Supported, but the model has not been downloaded yet.
  downloadable,

  /// The system is downloading the model now.
  downloading,

  /// Not offered on this phone, or the status could not be read.
  unavailable;

  /// Reads the platform's reply. Anything unknown is [unavailable].
  static OnDeviceStatus parse(Object? raw) {
    return switch (raw) {
      'available' => available,
      'downloadable' => downloadable,
      'downloading' => downloading,
      _ => unavailable,
    };
  }
}
