import 'package:flutter/material.dart';

import '../ui/theme.dart';

/// Пример ЭФЕМЕРНОГО состояния: выбранный звук нужен только этому экрану,
/// поэтому хватает setState — Provider здесь был бы лишним.
class NatureSoundsScreen extends StatefulWidget {
  const NatureSoundsScreen({super.key});

  @override
  State<NatureSoundsScreen> createState() => _NatureSoundsScreenState();
}

class _NatureSoundsScreenState extends State<NatureSoundsScreen> {
  static const _sounds = [
    ('Rain', 'Soft rain outside the window', Icons.water_drop_outlined, Color(0xFF5CC8F5)),
    ('Forest', 'Birds and rustling leaves', Icons.forest_outlined, Color(0xFF7EDC9A)),
    ('Waves', 'Surf at sunrise', Icons.waves, Color(0xFF8EA8FF)),
    ('Campfire', 'Crackling logs', Icons.local_fire_department_outlined, Color(0xFFFFBC5C)),
  ];
  String? _playing;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Nature sounds')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          const Text('Background for breathing, focus or sleep. Tap again to turn it off.',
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
              for (final (name, hint, icon, color) in _sounds)
                _SoundTile(
                  name: name,
                  hint: hint,
                  icon: icon,
                  color: color,
                  playing: _playing == name,
                  onTap: () => setState(() => _playing = _playing == name ? null : name),
                ),
            ],
          ),
          const SizedBox(height: 18),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: _playing == null
                ? const SizedBox.shrink()
                : Card(
                    key: ValueKey(_playing),
                    child: ListTile(
                      leading: const Icon(Icons.graphic_eq, color: AppColors.primary),
                      title: Text('Now playing: $_playing'),
                      trailing: IconButton(
                        icon: const Icon(Icons.stop_circle_outlined),
                        onPressed: () => setState(() => _playing = null),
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
  const _SoundTile({
    required this.name,
    required this.hint,
    required this.icon,
    required this.color,
    required this.playing,
    required this.onTap,
  });

  final String name;
  final String hint;
  final IconData icon;
  final Color color;
  final bool playing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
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
                  Icon(icon, color: color, size: 30),
                  const Spacer(),
                  Icon(playing ? Icons.pause_circle_filled : Icons.play_circle_outline,
                      color: playing ? color : AppColors.textMuted, size: 28),
                ],
              ),
              const Spacer(),
              Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(hint, style: const TextStyle(fontSize: 13, color: AppColors.textMuted)),
            ],
          ),
        ),
      ),
    );
  }
}
