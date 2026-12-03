import '../domain/inference_path.dart';

/// One debug line for the path that was picked.
String pathMessage(InferencePath path) {
  return switch (path) {
    InferencePath.onDevice => 'path: on-device',
    InferencePath.cloud => 'path: cloud fallback',
    InferencePath.unsupported =>
      'path: unsupported. On-device GenAI is not available on this device, '
          'and cloud fallback is off.',
  };
}
