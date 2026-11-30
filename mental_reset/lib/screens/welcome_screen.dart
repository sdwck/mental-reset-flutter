import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../ui/theme.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GradientBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
            child: Column(
              children: [
                const Spacer(flex: 3),
                const AppLogo(size: 112),
                const SizedBox(height: 32),
                const Text('Mental Reset',
                    style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
                const SizedBox(height: 10),
                const Text(
                  'Find a moment for yourself.\nBreathing, meditation, focus and art therapy.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, height: 1.4, color: AppColors.textMuted),
                ),
                const SizedBox(height: 28),
                Wrap(
                  spacing: 10,
                  children: [
                    for (final s in practiceStyles.values)
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: s.color.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(s.icon, color: s.color, size: 22),
                      ),
                  ],
                ),
                const Spacer(flex: 4),
                FilledButton(
                  onPressed: () => context.go('/auth'),
                  child: const Text('Get started'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
