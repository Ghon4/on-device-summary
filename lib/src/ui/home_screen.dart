import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../settings/fallback_settings.dart';
import 'path_message.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final path = ref.watch(selectedPathProvider);
    final cloudOptedIn = ref.watch(fallbackSettingsProvider);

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
          const SizedBox(height: 16),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cloud fallback'),
            value: cloudOptedIn,
            onChanged: (value) {
              ref
                  .read(fallbackSettingsProvider.notifier)
                  .setCloudOptedIn(value);
            },
          ),
        ],
      ),
    );
  }
}
