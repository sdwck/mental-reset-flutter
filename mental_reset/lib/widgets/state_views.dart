import 'package:flutter/material.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({super.key});

  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

/// L6: плашка над списком — данные из кэша и/или есть неотправленные изменения.
class OfflineBanner extends StatelessWidget {
  const OfflineBanner({
    super.key,
    required this.offline,
    required this.cachedAt,
    required this.pending,
    required this.syncing,
    required this.onSync,
  });

  final bool offline;
  final DateTime? cachedAt;
  final int pending;
  final bool syncing;
  final VoidCallback onSync;

  static String _time(DateTime t) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.day)}.${two(t.month)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = offline ? 'Нет связи с сервером' : 'Есть неотправленные изменения';
    final details = [
      if (offline && cachedAt != null) 'данные от ${_time(cachedAt!)}',
      if (pending > 0) 'ждут отправки: $pending',
    ].join(', ');
    final color = TextStyle(color: scheme.onTertiaryContainer);
    return Material(
      color: scheme.tertiaryContainer,
      child: ListTile(
        key: const Key('offline-banner'),
        leading: Icon(offline ? Icons.cloud_off : Icons.cloud_upload,
            color: scheme.onTertiaryContainer),
        title: Text(title, style: color),
        subtitle: details.isEmpty ? null : Text(details, style: color),
        trailing: syncing
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : TextButton(onPressed: onSync, child: const Text('Синхронизировать')),
      ),
    );
  }
}

class ErrorView extends StatelessWidget {
  const ErrorView({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 48, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Повторить'),
            ),
          ],
        ),
      ),
    );
  }
}
