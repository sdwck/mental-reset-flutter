import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/result.dart';
import '../data/session.dart';
import '../state/sessions_model.dart';
import '../ui/theme.dart';
import '../widgets/state_views.dart';

/// Детали сессии: экран сам загружает запись по id через репозиторий
/// и рисует свои три состояния.
class SessionDetailScreen extends StatefulWidget {
  const SessionDetailScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  State<SessionDetailScreen> createState() => _SessionDetailScreenState();
}

class _SessionDetailScreenState extends State<SessionDetailScreen> {
  late Future<Result<MindfulSession>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = context.read<SessionsModel>().fetch(widget.sessionId);
  }

  @override
  Widget build(BuildContext context) {
    // Если запись отредактировали — берём свежую версию из общей модели.
    final fresh = context.select<SessionsModel, MindfulSession?>(
        (m) => m.byId(widget.sessionId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Сессия', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
        actions: [
          IconButton(
            tooltip: 'Редактировать',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/journal/session/${widget.sessionId}/edit'),
          ),
        ],
      ),
      body: FutureBuilder<Result<MindfulSession>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const LoadingView();
          }
          return switch (snap.data!) {
            Err(:final message) => ErrorView(
                message: message,
                onRetry: () => setState(_load),
              ),
            Ok(:final value) => _Details(session: fresh ?? value),
          };
        },
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.session});

  final MindfulSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final style = practiceStyle(s.practiceType);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      children: [
        // Цветная шапка по типу практики.
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: style.gradient,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: style.color.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.background.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(style.icon, color: Colors.white, size: 30),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(style.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(style.tagline,
                            style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.75))),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(s.title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.15)),
              const SizedBox(height: 8),
              Text(formatDate(s.createdAt), style: TextStyle(color: Colors.white.withValues(alpha: 0.75))),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            StatTile(value: '${s.durationMin} мин', label: 'длительность', icon: Icons.timer_outlined),
            const SizedBox(width: 12),
            StatTile(
              value: s.soundEnabled ? 'Со звуком' : 'Тишина',
              label: 'сопровождение',
              icon: s.soundEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
            ),
          ],
        ),
        const SectionTitle('ЗАМЕТКИ И НАМЕРЕНИЯ'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Text(s.notes.isEmpty ? 'Без заметок' : s.notes,
                style: const TextStyle(fontSize: 16, height: 1.45)),
          ),
        ),
      ],
    );
  }
}
