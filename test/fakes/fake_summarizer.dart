import 'dart:async';

import 'package:ondevice_ai/src/domain/summary_result.dart';
import 'package:ondevice_ai/src/summarizer/summarizer.dart';

/// Test double for a [Summarizer]. Counts calls and never touches a network.
class FakeSummarizer implements Summarizer {
  FakeSummarizer({this._onSummarize});

  final Future<SummaryResult> Function(String text)? _onSummarize;

  int callCount = 0;
  final List<String> inputs = [];

  @override
  Future<SummaryResult> summarize(String text, {void Function()? onRetrying}) {
    callCount++;
    inputs.add(text);
    final handler = _onSummarize;
    if (handler == null) {
      throw StateError('FakeSummarizer has no handler');
    }
    return handler(text);
  }
}
