import '../domain/summary_result.dart';

/// What the summary area of the screen is showing.
sealed class SummaryState {
  const SummaryState();
}

class SummaryIdle extends SummaryState {
  const SummaryIdle();
}

class SummaryLoading extends SummaryState {
  const SummaryLoading({this.retrying = false});

  /// True while an overloaded cloud call waits for its one retry.
  final bool retrying;
}

class SummarySuccess extends SummaryState {
  const SummarySuccess(this.result);

  final SummaryResult result;
}

/// The run failed. [text] is kept so a retry can run it again.
class SummaryFailure extends SummaryState {
  const SummaryFailure({required this.message, required this.text});

  final String message;
  final String text;
}

/// No path can run, or the chosen one cannot run here.
class SummaryUnavailable extends SummaryState {
  const SummaryUnavailable(this.message);

  final String message;
}
