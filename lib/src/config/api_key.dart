/// Gemini key, compiled in from the local, untracked config file:
///
///   flutter run --dart-define-from-file=config/gemini.local.json
///
/// Empty when the file was not passed.
const geminiApiKey = String.fromEnvironment('GEMINI_API_KEY');
