import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderException;

import '../domain/inference_path.dart';
import '../providers.dart';
import '../settings/fallback_settings.dart';
import 'summarizer.dart';
import 'summary_state.dart';

const unavailableMessage =
    'Summarizing is not available on this device. Turn on cloud fallback to '
    'send the text to the cloud service instead.';

/// Runs one summary at a time and exposes the state the screen draws.
///
/// The path is chosen on every run from the capability service and the
/// current cloud switch. The cloud summarizer is only read when that
/// choice is the cloud path.
class SummaryController extends Notifier<SummaryState> {
  @override
  SummaryState build() => const SummaryIdle();

  Future<void> summarize(String text) async {
    final input = text.trim();
    if (input.isEmpty || state is SummaryLoading) return;
    state = const SummaryLoading();

    SummaryState next;
    try {
      final path = await ref
          .read(capabilityServiceProvider)
          .select(cloudOptedIn: ref.read(fallbackSettingsProvider));
      final summarizer = switch (path) {
        InferencePath.onDevice => ref.read(onDeviceSummarizerProvider),
        InferencePath.cloud => ref.read(cloudSummarizerProvider),
        InferencePath.unsupported => null,
      };
      if (summarizer == null) {
        next = const SummaryUnavailable(unavailableMessage);
      } else {
        next = SummarySuccess(
          await summarizer.summarize(
            input,
            onRetrying: () {
              if (ref.mounted) state = const SummaryLoading(retrying: true);
            },
          ),
        );
      }
    } on SummarizerUnavailableException catch (e) {
      next = SummaryUnavailable(e.message);
    } on ProviderException catch (e) {
      // The cloud guard refused to build while the switch was off.
      final cause = e.exception;
      next = cause is SummarizerUnavailableException
          ? SummaryUnavailable(cause.message)
          : SummaryFailure(
              message: 'Something went wrong. Try again.',
              text: input,
            );
    } on SummarizerException catch (e) {
      next = SummaryFailure(message: e.message, text: input);
    } catch (_) {
      next = SummaryFailure(
        message: 'Something went wrong. Try again.',
        text: input,
      );
    }
    if (ref.mounted) state = next;
  }

  /// Runs the last failed text again.
  Future<void> retry() {
    final current = state;
    if (current is! SummaryFailure) return Future.value();
    return summarize(current.text);
  }
}

final summaryControllerProvider =
    NotifierProvider<SummaryController, SummaryState>(SummaryController.new);
