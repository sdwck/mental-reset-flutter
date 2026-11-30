import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../state/sessions_model.dart';
import '../ui/theme.dart';

/// Главный экран: приветствие, сводка за неделю и каталог практик.
/// Нажатие на практику открывает форму новой сессии с уже выбранным типом.
class ActivitiesHubScreen extends StatelessWidget {
  const ActivitiesHubScreen({super.key});

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 5) return 'Good night';
    if (h < 12) return 'Good morning';
    if (h < 18) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    // select — перестраиваемся только при изменении этих чисел.
    final week = context.select<SessionsModel, (int, int)>((m) => (m.weekCount, m.weekMinutes));

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/home/new-session'),
        icon: const Icon(Icons.add),
        label: const Text('New session'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 100),
          children: [
            Text(_greeting(), style: const TextStyle(fontSize: 15, color: AppColors.textMuted)),
            const SizedBox(height: 4),
            const Text('How are you today?', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            Row(
              children: [
                StatTile(value: '${week.$1}', label: 'sessions this week', icon: Icons.event_available),
                const SizedBox(width: 12),
                StatTile(value: '${week.$2}', label: 'minutes this week', icon: Icons.timelapse),
              ],
            ),
            const SectionTitle('PRACTICES'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.95,
              children: [
                for (final e in practiceStyles.entries)
                  _PracticeTile(
                    style: e.value,
                    onTap: () => context.push('/home/new-session?type=${e.key}'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PracticeTile extends StatelessWidget {
  const _PracticeTile({required this.style, required this.onTap});

  final PracticeStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: style.gradient,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: style.color.withValues(alpha: 0.35)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.background.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(style.icon, color: Colors.white, size: 26),
                ),
                const Spacer(),
                Text(style.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(style.tagline,
                    style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.75))),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
