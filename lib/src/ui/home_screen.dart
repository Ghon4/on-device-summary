import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/summary_result.dart';
import '../providers.dart';
import '../settings/fallback_settings.dart';
import '../summarizer/summary_controller.dart';
import '../summarizer/summary_state.dart';
import 'path_message.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = ref.watch(selectedPathProvider);
    final cloudOptedIn = ref.watch(fallbackSettingsProvider);
    final summary = ref.watch(summaryControllerProvider);
    final loading = summary is SummaryLoading;

    return Scaffold(
      appBar: AppBar(title: const Text('On-device summary')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          path.when(
            data: (value) =>
                Text(pathMessage(value), key: const Key('path-line')),
            loading: () => const Text('Checking device...'),
            error: (_, _) => const Text('Could not check this device.'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cloud fallback'),
            subtitle: const Text(
              'When on-device is not available, send the text to the Gemini '
              'API. Off by default.',
            ),
            value: cloudOptedIn,
            onChanged: (value) {
              ref
                  .read(fallbackSettingsProvider.notifier)
                  .setCloudOptedIn(value);
            },
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('input-field'),
            controller: _controller,
            enabled: !loading,
            minLines: 4,
            maxLines: 10,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'Text to summarize',
            ),
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              final canRun = !loading && _controller.text.trim().isNotEmpty;
              return FilledButton(
                key: const Key('summarize-button'),
                onPressed: canRun
                    ? () => ref
                          .read(summaryControllerProvider.notifier)
                          .summarize(_controller.text)
                    : null,
                child: const Text('Summarize'),
              );
            },
          ),
          const SizedBox(height: 24),
          _SummaryArea(state: summary),
        ],
      ),
    );
  }
}

class _SummaryArea extends ConsumerWidget {
  const _SummaryArea({required this.state});

  final SummaryState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (state) {
      SummaryIdle() => const SizedBox.shrink(),
      SummaryLoading() => const Center(
        child: CircularProgressIndicator(key: Key('loading')),
      ),
      SummarySuccess(:final result) => _ResultCard(result: result),
      SummaryFailure(:final message) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            key: const Key('error-message'),
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            key: const Key('retry-button'),
            onPressed: () =>
                ref.read(summaryControllerProvider.notifier).retry(),
            child: const Text('Retry'),
          ),
        ],
      ),
      SummaryUnavailable(:final message) => Text(
        message,
        key: const Key('unavailable-message'),
      ),
    };
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final SummaryResult result;

  @override
  Widget build(BuildContext context) {
    return Card(
      key: const Key('result-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Chip(
              key: const Key('category-chip'),
              label: Text(result.category.name),
            ),
            const SizedBox(height: 12),
            Text(result.summary, key: const Key('summary-text')),
          ],
        ),
      ),
    );
  }
}
