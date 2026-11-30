import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/result.dart';
import '../data/session.dart';
import '../state/sessions_model.dart';
import '../ui/theme.dart';
import '../widgets/state_views.dart';

/// Дневник: список сессий из общей модели. Три состояния: loading / data / error.
class JournalScreen extends StatelessWidget {
  const JournalScreen({super.key});

  Future<void> _delete(BuildContext context, MindfulSession s) async {
    // read — в callback-е: подписка не нужна, только вызов метода.
    final r = await context.read<SessionsModel>().remove(s.id);
    if (!context.mounted) return;
    final text = switch (r) {
      Ok() => 'Session "${s.title}" deleted',
      Err(:final message) => 'Could not delete: $message',
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _sync(BuildContext context) async {
    final report = await context.read<SessionsModel>().syncNow();
    if (!context.mounted || report == null) return;
    final text = report.left > 0
        ? 'Server unavailable, still queued: ${report.left}'
        : 'Synced: ${report.sent}'
            '${report.dropped > 0 ? ', rejected by server: ${report.dropped}' : ''}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    // watch — в build: экран перестраивается при каждом notifyListeners().
    final model = context.watch<SessionsModel>();

    final Widget body = switch (model.status) {
      LoadStatus.loading => const LoadingView(),
      LoadStatus.error => ErrorView(
          message: model.error ?? 'Error',
          onRetry: () => context.read<SessionsModel>().load(),
        ),
      LoadStatus.data => model.items.isEmpty
          ? EmptyView(
              icon: Icons.auto_stories_outlined,
              title: 'No sessions yet',
              text: 'Pick a practice on the home screen and it will show up here.',
              action: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size(180, 48)),
                onPressed: () => context.go('/home'),
                icon: const Icon(Icons.spa_outlined),
                label: const Text('Go to practices'),
              ),
            )
          : RefreshIndicator(
              onRefresh: () => context.read<SessionsModel>().load(),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  Row(
                    children: [
                      StatTile(value: '${model.items.length}', label: 'sessions total', icon: Icons.auto_stories_outlined),
                      const SizedBox(width: 12),
                      StatTile(value: '${model.totalMinutes}', label: 'mindful minutes', icon: Icons.timelapse),
                    ],
                  ),
                  const SectionTitle('HISTORY'),
                  for (final s in model.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Dismissible(
                        key: ValueKey(s.id), // ключ по id, а не по индексу
                        direction: DismissDirection.endToStart,
                        background: Container(
                          decoration: BoxDecoration(
                            color: Colors.redAccent.withValues(alpha: 0.85),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 22),
                          child: const Icon(Icons.delete_outline),
                        ),
                        onDismissed: (_) => _delete(context, s),
                        child: _SessionCard(session: s, pending: model.isPending(s.id)),
                      ),
                    ),
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text('Swipe a card left to delete it',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ),
                ],
              ),
            ),
    };

    final showBanner = model.status == LoadStatus.data && (model.isOffline || model.pendingCount > 0);

    return Scaffold(
      appBar: AppBar(title: const Text('Journal')),
      body: Column(
        children: [
          if (showBanner)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: OfflineBanner(
                offline: model.isOffline,
                cachedAt: model.cachedAt,
                pending: model.pendingCount,
                syncing: model.syncing,
                onSync: () => _sync(context),
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.session, required this.pending});

  final MindfulSession session;
  final bool pending;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final style = practiceStyle(s.practiceType);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/journal/session/${s.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
          child: Row(
            children: [
              PracticeBadge(type: s.practiceType),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Text('${style.name} · ${s.durationMin} min · ${formatDate(s.createdAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
                  ],
                ),
              ),
              // L6: запись изменена без сети и ещё не на сервере.
              pending
                  ? const Tooltip(
                      message: 'Not sent to the server yet',
                      child: Icon(Icons.cloud_upload_outlined, color: AppColors.primary,
                          semanticLabel: 'not synced'),
                    )
                  : const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}
