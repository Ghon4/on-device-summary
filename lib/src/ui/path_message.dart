import '../domain/inference_path.dart';
import '../domain/on_device_status.dart';

/// Banner title when the model is not on the phone yet. Only used for
/// [OnDeviceStatus.downloadable] and [OnDeviceStatus.downloading].
String modelStatusTitle(OnDeviceStatus status) {
  return status == OnDeviceStatus.downloading
      ? 'Downloading the model'
      : 'Model not downloaded yet';
}

/// One sentence under [modelStatusTitle].
String modelStatusDetail(OnDeviceStatus status) {
  return status == OnDeviceStatus.downloading
      ? 'Summaries will run on this phone once it finishes.'
      : 'Download it below to summarize on this phone.';
}

/// Short label for where a summary runs.
String pathStatusTitle(InferencePath path) {
  return switch (path) {
    InferencePath.onDevice => 'On this phone',
    InferencePath.cloud => 'Cloud fallback',
    InferencePath.unsupported => 'Not available on this device',
  };
}

/// One sentence under [pathStatusTitle].
String pathStatusDetail(InferencePath path) {
  return switch (path) {
    InferencePath.onDevice =>
      'The summary runs here. The text never leaves this phone.',
    InferencePath.cloud => 'The summary is sent to Google\'s Gemini API.',
    InferencePath.unsupported =>
      'On-device is not available here, and cloud fallback is off.',
  };
}
