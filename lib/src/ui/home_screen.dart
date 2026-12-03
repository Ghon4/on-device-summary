import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../capability/on_device_model.dart';
import '../domain/inference_path.dart';
import '../domain/on_device_status.dart';
import '../domain/summary_result.dart';
import '../settings/fallback_settings.dart';
import '../summarizer/summary_controller.dart';
import '../summarizer/summary_state.dart';
import 'path_message.dart';

const _cloudSwitchCopy =
    'Off: text never leaves this phone. On: text is sent to Google\'s Gemini API.';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  /// The status is only polled while the app is in front.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final status = ref.read(onDeviceStatusProvider.notifier);
    switch (state) {
      case AppLifecycleState.paused:
        status.pause();
      case AppLifecycleState.resumed:
        status.resume();
        ref.read(modelDownloadProvider.notifier).checkConnection();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final path = ref.watch(selectedPathProvider);
    final modelStatus = ref.watch(onDeviceStatusProvider).value;
    final download = ref.watch(modelDownloadProvider);
    final cloudOptedIn = ref.watch(fallbackSettingsProvider);
    final summary = ref.watch(summaryControllerProvider);
    final modelBusy =
        modelStatus == OnDeviceStatus.downloading ||
        download is DownloadRunning;
    final loading = summary is SummaryLoading;
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('On-device summary')),
      body: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          path.when(
            data: (value) =>
                value == InferencePath.unsupported &&
                    (modelStatus == OnDeviceStatus.downloadable ||
                        modelStatus == OnDeviceStatus.downloading)
                ? _StatusBanner.forModel(context, modelStatus!)
                : _StatusBanner.forPath(context, value),
            loading: () => _StatusBanner(
              title: 'Checking this phone',
              detail: 'Looking up where a summary can run.',
              background: scheme.surfaceContainerHighest,
              foreground: scheme.onSurface,
              icon: Icons.hourglass_empty,
            ),
            error: (_, _) => _StatusBanner(
              title: 'Could not check this device',
              detail: 'The status could not be read.',
              background: scheme.errorContainer,
              foreground: scheme.onErrorContainer,
              icon: Icons.error_outline,
            ),
          ),
          _DownloadCard(status: modelStatus, download: download),
          const SizedBox(height: 12),
          Material(
            color: scheme.surfaceContainerLow,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 4,
              ),
              title: Text(
                'Cloud fallback',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  _cloudSwitchCopy,
                  style: textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurface,
                    height: 1.35,
                  ),
                ),
              ),
              value: cloudOptedIn,
              onChanged: (value) {
                ref
                    .read(fallbackSettingsProvider.notifier)
                    .setCloudOptedIn(value);
              },
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('input-field'),
            controller: _controller,
            enabled: !loading,
            minLines: 4,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              hintText: 'Paste a note to summarize',
            ),
          ),
          const SizedBox(height: 12),
          ListenableBuilder(
            listenable: _controller,
            builder: (context, _) {
              final canRun =
                  !loading && !modelBusy && _controller.text.trim().isNotEmpty;
              return SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('summarize-button'),
                  onPressed: canRun
                      ? () {
                          FocusScope.of(context).unfocus();
                          HapticFeedback.lightImpact();
                          ref
                              .read(summaryControllerProvider.notifier)
                              .summarize(_controller.text);
                        }
                      : null,
                  child: const Text('Summarize'),
                ),
              );
            },
          ),
          const SizedBox(height: 16),
          _SummaryArea(state: summary),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.title,
    required this.detail,
    required this.background,
    required this.foreground,
    required this.icon,
  });

  factory _StatusBanner.forPath(BuildContext context, InferencePath path) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground, icon) = switch (path) {
      InferencePath.onDevice => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
        Icons.smartphone_outlined,
      ),
      InferencePath.cloud => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
        Icons.cloud_outlined,
      ),
      InferencePath.unsupported => (
        scheme.errorContainer,
        scheme.onErrorContainer,
        Icons.phonelink_off_outlined,
      ),
    };
    return _StatusBanner(
      title: pathStatusTitle(path),
      detail: pathStatusDetail(path),
      background: background,
      foreground: foreground,
      icon: icon,
    );
  }

  /// Banner for a phone whose model is not downloaded yet.
  factory _StatusBanner.forModel(BuildContext context, OnDeviceStatus status) {
    final scheme = Theme.of(context).colorScheme;
    return _StatusBanner(
      title: modelStatusTitle(status),
      detail: modelStatusDetail(status),
      background: scheme.secondaryContainer,
      foreground: scheme.onSecondaryContainer,
      icon: Icons.download_for_offline_outlined,
    );
  }

  final String title;
  final String detail;
  final Color background;
  final Color foreground;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('path-status'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 20,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  detail,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 16,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Offers the one-time model download and follows it to the end.
class _DownloadCard extends ConsumerStatefulWidget {
  const _DownloadCard({required this.status, required this.download});

  final OnDeviceStatus? status;
  final ModelDownloadState download;

  @override
  ConsumerState<_DownloadCard> createState() => _DownloadCardState();
}

class _DownloadCardState extends ConsumerState<_DownloadCard> {
  @override
  void initState() {
    super.initState();
    // Say so up front when the phone is offline instead of after a tap.
    Future.microtask(() {
      if (mounted) ref.read(modelDownloadProvider.notifier).checkConnection();
    });
  }

  void _start() => ref.read(modelDownloadProvider.notifier).start();

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final download = widget.download;
    final notReady =
        status == OnDeviceStatus.downloadable ||
        status == OnDeviceStatus.downloading;
    final done = status == OnDeviceStatus.available && download is DownloadDone;
    if (!notReady && !done) return const SizedBox.shrink();

    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final body = textTheme.bodyMedium?.copyWith(height: 1.35);

    final Widget content;
    if (done) {
      content = Column(
        key: const Key('download-done'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Model downloaded', style: _cardTitle(textTheme)),
          const SizedBox(height: 6),
          Text('Summaries now run on this phone.', style: body),
        ],
      );
    } else if (download is DownloadRunning ||
        status == OnDeviceStatus.downloading) {
      final fraction = download is DownloadRunning ? download.fraction : null;
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Downloading the model', style: _cardTitle(textTheme)),
          const SizedBox(height: 6),
          Text(
            'Android is downloading it. This can take a few minutes.',
            style: body,
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              key: const Key('download-progress'),
              value: fraction,
              minHeight: 6,
              color: scheme.primary,
              backgroundColor: scheme.surfaceContainerHighest,
            ),
          ),
          if (fraction != null) ...[
            const SizedBox(height: 8),
            Text('${(fraction * 100).round()}%', style: body),
          ],
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Download the on-device model', style: _cardTitle(textTheme)),
          const SizedBox(height: 6),
          Text(
            'A large one-time download that Android manages. '
            'It needs an internet connection.',
            style: body,
          ),
          if (download is DownloadOffline) ...[
            const SizedBox(height: 10),
            Text(
              'You are offline. Connect to the internet, then tap Download.',
              key: const Key('download-offline'),
              style: body?.copyWith(color: scheme.error),
            ),
          ],
          if (download is DownloadFailed) ...[
            const SizedBox(height: 10),
            Text(
              download.message,
              key: const Key('download-error'),
              style: body?.copyWith(color: scheme.error),
            ),
          ],
          const SizedBox(height: 14),
          if (download is DownloadFailed)
            OutlinedButton(
              key: const Key('download-retry-button'),
              onPressed: _start,
              child: const Text('Retry'),
            )
          else
            FilledButton.tonal(
              key: const Key('download-button'),
              onPressed: _start,
              child: const Text('Download'),
            ),
        ],
      );
    }

    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Card(
        key: const Key('download-card'),
        child: Padding(padding: const EdgeInsets.all(20), child: content),
      ),
    );
  }

  TextStyle? _cardTitle(TextTheme textTheme) =>
      textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600);
}

class _SummaryArea extends ConsumerWidget {
  const _SummaryArea({required this.state});

  final SummaryState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return switch (state) {
      SummaryIdle() => const SizedBox.shrink(),
      SummaryLoading(:final retrying) => _LoadingCard(retrying: retrying),
      SummarySuccess(:final result) => _CardEntrance(
        key: const ValueKey('success'),
        child: _ResultCard(result: result),
      ),
      SummaryFailure(:final message) => _CardEntrance(
        key: const ValueKey('failure'),
        child: _MessageCard(
          cardKey: const Key('error-card'),
          message: message,
          messageKey: const Key('error-message'),
          emphasize: true,
          action: OutlinedButton(
            key: const Key('retry-button'),
            onPressed: () =>
                ref.read(summaryControllerProvider.notifier).retry(),
            child: const Text('Retry'),
          ),
        ),
      ),
      SummaryUnavailable(:final message) => _CardEntrance(
        key: const ValueKey('unavailable'),
        child: _MessageCard(
          cardKey: const Key('unavailable-card'),
          message: message,
          messageKey: const Key('unavailable-message'),
        ),
      ),
    };
  }
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({this.retrying = false});

  final bool retrying;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Summarizing',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                key: const Key('loading'),
                minHeight: 6,
                color: scheme.primary,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            if (retrying) ...[
              const SizedBox(height: 12),
              Text(
                'Retrying',
                key: const Key('retrying-note'),
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: scheme.onSurface, height: 1.35),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.cardKey,
    required this.message,
    required this.messageKey,
    this.emphasize = false,
    this.action,
  });

  final Key cardKey;
  final String message;
  final Key messageKey;
  final bool emphasize;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.titleMedium?.copyWith(
      height: 1.35,
      color: emphasize ? scheme.error : scheme.onSurface,
    );
    return Card(
      key: cardKey,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message, key: messageKey, style: style),
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});

  final SummaryResult result;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      key: const Key('result-card'),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              result.summary,
              key: const Key('summary-text'),
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(height: 1.35, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            Chip(
              key: const Key('category-chip'),
              label: Text(result.category.name),
              visualDensity: VisualDensity.compact,
              side: BorderSide.none,
              backgroundColor: scheme.secondaryContainer,
              labelStyle: TextStyle(
                color: scheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardEntrance extends StatefulWidget {
  const _CardEntrance({super.key, required this.child});

  final Widget child;

  @override
  State<_CardEntrance> createState() => _CardEntranceState();
}

class _CardEntranceState extends State<_CardEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    final slide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    return FadeTransition(
      key: const Key('card-entrance'),
      opacity: fade,
      child: SlideTransition(position: slide, child: widget.child),
    );
  }
}
