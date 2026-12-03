import '../domain/summary_result.dart';

/// Summarizes text and files it under one category.
abstract interface class Summarizer {
  /// [onRetrying] runs once, before a single retry of an overloaded cloud
  /// call. Other summarizers ignore it.
  Future<SummaryResult> summarize(String text, {void Function()? onRetrying});
}

/// The summarizer ran and failed. The screen shows [message] and offers a
/// retry.
class SummarizerException implements Exception {
  const SummarizerException(this.message);

  final String message;

  @override
  String toString() => 'SummarizerException: $message';
}

/// The summarizer cannot run here at all, so a retry would not help. The
/// screen shows [message] as a plain notice.
class SummarizerUnavailableException implements Exception {
  const SummarizerUnavailableException(this.message);

  final String message;

  @override
  String toString() => 'SummarizerUnavailableException: $message';
}
