import '../domain/inference_path.dart';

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
