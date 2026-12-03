import 'package:flutter/services.dart';

import '../domain/note_category.dart';
import '../domain/summary_result.dart';
import 'summarizer.dart';

/// Name of the platform channel the on-device model is reached through.
const onDeviceChannelName = 'ondevice_ai/genai';

/// Summarizes with the ML Kit GenAI model on the phone.
///
/// The text stays on the device. The Dart side only talks to a platform
/// channel: `summarize` takes `{text}` and answers
/// `{summary, category}`. When no platform code answers the channel, or it
/// reports `unavailable`, this throws [SummarizerUnavailableException]
/// instead of crashing.
class OnDeviceSummarizer implements Summarizer {
  OnDeviceSummarizer({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel(onDeviceChannelName);

  final MethodChannel _channel;

  @override
  Future<SummaryResult> summarize(
    String text, {
    void Function()? onRetrying,
  }) async {
    final Object? reply;
    try {
      reply = await _channel.invokeMethod<Object?>('summarize', {'text': text});
    } on MissingPluginException {
      throw const SummarizerUnavailableException(
        'The on-device model is not available in this build.',
      );
    } on PlatformException catch (e) {
      if (e.code == 'unavailable') {
        throw const SummarizerUnavailableException(
          'The on-device model is not ready on this phone.',
        );
      }
      throw const SummarizerException(
        'The on-device model could not summarize this text.',
      );
    }

    if (reply is! Map) {
      throw const SummarizerException(
        'The on-device model returned an unreadable answer.',
      );
    }
    final summary = reply['summary'];
    if (summary is! String || summary.trim().isEmpty) {
      throw const SummarizerException(
        'The on-device model returned no summary.',
      );
    }
    final category = reply['category'];
    return SummaryResult(
      summary: summary.trim(),
      category: parseCategory(category is String ? category : null),
    );
  }
}
