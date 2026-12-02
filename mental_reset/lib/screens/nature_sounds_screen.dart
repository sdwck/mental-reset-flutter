import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../audio/sound_service.dart';
import '../ui/theme.dart';

/// Звуки природы. Воспроизведением владеет общий SoundService,
/// поэтому звук не обрывается при переходе на другие вкладки или в практику.
class NatureSoundsScreen extends StatelessWidget {
  const NatureSoundsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sound = context.watch<SoundService>();
    final playing = sound.current;
    return Scaffold(
      appBar: AppBar(title: const Text('Nature sounds')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          const Text('Background for breathing, focus or sleep. Keeps playing in other tabs. Tap again to stop.',
              style: TextStyle(color: AppColors.textMuted)),
          const SizedBox(height: 18),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 0.95,
            children: [
              for (final e in ambientSounds.entries)
                _SoundTile(
                  sound: e.value,
                  playing: playing == e.key,
                  onTap: () => sound.toggle(e.key),
                ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: playing == null
                ? const SizedBox.shrink()
                : Card(
                    key: ValueKey(playing),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
                      child: Column(
                        children: [
                          ListTile(
                            leading: const Icon(Icons.graphic_eq, color: AppColors.primary),
                            title: Text('Now playing: ${ambientSounds[playing]!.name}'),
                            trailing: IconButton(
                              icon: const Icon(Icons.stop_circle_outlined),
                              onPressed: sound.stop,
                            ),
                          ),
                          Row(
                            children: [
                              const SizedBox(width: 16),
                              const Icon(Icons.volume_down, color: AppColors.textMuted),
                              Expanded(
                                child: Slider(value: sound.volume, onChanged: sound.setVolume),
                              ),
                              const Icon(Icons.volume_up, color: AppColors.textMuted),
                              const SizedBox(width: 16),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _SoundTile extends StatelessWidget {
  const _SoundTile({required this.sound, required this.playing, required this.onTap});

  final AmbientSound sound;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = sound.color;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: playing ? color.withValues(alpha: 0.28) : AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: playing ? color : AppColors.outline, width: playing ? 1.5 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(sound.icon, color: color, size: 30),
                  const Spacer(),
                  Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_outline,
                      color: playing ? color : AppColors.textMuted, size: 28),
                ],
              ),
              const Spacer(),
              Text(sound.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(sound.hint, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            ],
          ),
        ),
      ),
    );
  }
}
