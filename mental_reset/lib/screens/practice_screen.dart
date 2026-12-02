import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../audio/sound_service.dart';
import '../core/result.dart';
import '../data/session.dart';
import '../state/sessions_model.dart';
import '../ui/theme.dart';

/// Сама практика: дыхание, медитация, фокус-таймер или холст.
/// По окончании сессия записывается в дневник одним нажатием.
class PracticeScreen extends StatelessWidget {
  const PracticeScreen({super.key, required this.type});

  final String type;

  @override
  Widget build(BuildContext context) => switch (type) {
        'breathe' => const BreathingPractice(),
        'meditation' => const MeditationPractice(),
        'timer' => const FocusTimerPractice(),
        'canvas' => const CanvasPractice(),
        _ => Scaffold(appBar: AppBar(), body: const Center(child: Text('Unknown practice'))),
      };
}

String _mmss(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

// ---------------------------------------------------------------------------
// Общая обвязка: фон, кнопка звука, «Finish» и сохранение в дневник.
// ---------------------------------------------------------------------------

class _PracticeFrame extends StatelessWidget {
  const _PracticeFrame({required this.type, required this.child, this.onFinish});

  final String type;
  final Widget child;
  final VoidCallback? onFinish;

  @override
  Widget build(BuildContext context) {
    final style = practiceStyle(type);
    return Scaffold(
      appBar: AppBar(
        title: Text(style.name, style: const TextStyle(fontWeight: FontWeight.w700)),
        backgroundColor: Colors.transparent,
        actions: [
          const _AmbientButton(),
          if (onFinish != null)
            TextButton(onPressed: onFinish, child: const Text('Finish')),
          const SizedBox(width: 4),
        ],
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [style.color.withValues(alpha: 0.22), AppColors.background],
          ),
        ),
        child: SafeArea(child: child),
      ),
    );
  }
}

/// Кнопка фонового звука в шапке практики: выбрать звук или выключить.
class _AmbientButton extends StatelessWidget {
  const _AmbientButton();

  @override
  Widget build(BuildContext context) {
    final sound = context.watch<SoundService>();
    return PopupMenuButton<String>(
      tooltip: 'Background sound',
      icon: Icon(sound.current == null ? Icons.music_off_outlined : Icons.music_note,
          color: sound.current == null ? AppColors.textMuted : ambientSounds[sound.current]!.color),
      onSelected: (k) => k == 'off' ? sound.stop() : sound.play(k),
      itemBuilder: (_) => [
        for (final e in ambientSounds.entries)
          PopupMenuItem(
            value: e.key,
            child: Row(children: [
              Icon(e.value.icon, color: e.value.color),
              const SizedBox(width: 12),
              Text(e.value.name),
              if (sound.current == e.key) ...[const Spacer(), const Icon(Icons.check, size: 18)],
            ]),
          ),
        const PopupMenuItem(
          value: 'off',
          child: Row(children: [Icon(Icons.music_off_outlined), SizedBox(width: 12), Text('Silence')]),
        ),
      ],
    );
  }
}

const _moods = ['Calm', 'Better', 'Same', 'Tense'];

/// Итог практики: сколько минут, настроение одним тапом, заметка по желанию.
/// Возвращает true, если сессия сохранена (или пользователь решил не сохранять и выйти).
Future<void> finishPractice(BuildContext context, {required String type, required int seconds}) async {
  final style = practiceStyle(type);
  final minutes = (seconds / 60).round().clamp(1, 120);
  final sound = context.read<SoundService>();
  final model = context.read<SessionsModel>();
  final noteCtrl = TextEditingController();
  String? mood;
  var saving = false;

  final saved = await showModalBottomSheet<bool>(
    useRootNavigator: true, // поверх нижней навигации, иначе кнопка сохранения под ней
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.of(sheetCtx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(style.icon, color: style.color),
              const SizedBox(width: 10),
              Text('Nice work · $minutes min',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 14),
            const Text('How do you feel now?', style: TextStyle(color: AppColors.textMuted)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              for (final m in _moods)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(m),
                  selected: mood == m,
                  selectedColor: style.color.withValues(alpha: 0.3),
                  onSelected: (_) => setSheet(() => mood = mood == m ? null : m),
                ),
            ]),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Note (optional)'),
            ),
            const SizedBox(height: 16),
            // Кнопки друг под другом: в теме FilledButton растягивается на всю ширину.
            FilledButton.icon(
              onPressed: saving
                  ? null
                  : () async {
                      setSheet(() => saving = true);
                      final r = await model.add(MindfulSession(
                        id: '',
                        title: mood == null ? style.name : '${style.name} · $mood',
                        practiceType: type,
                        durationMin: minutes,
                        notes: noteCtrl.text.trim(),
                        soundEnabled: sound.current != null,
                        createdAt: DateTime.now(),
                      ));
                      if (!sheetCtx.mounted) return;
                      if (r is Err<MindfulSession>) {
                        setSheet(() => saving = false);
                        ScaffoldMessenger.of(sheetCtx)
                            .showSnackBar(SnackBar(content: Text('Error: ${r.message}')));
                        return;
                      }
                      Navigator.pop(sheetCtx, true);
                    },
              icon: const Icon(Icons.bookmark_add_outlined),
              label: const Text('Save to journal'),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: saving ? null : () => Navigator.pop(sheetCtx, false),
                child: const Text("Don't save"),
              ),
            ),
          ],
        ),
      ),
    ),
  );
  noteCtrl.dispose();
  if (saved == null || !context.mounted) return; // закрыли свайпом — остаёмся в практике
  if (saved) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('✓ Saved: ${style.name}, $minutes min')));
  }
  context.pop();
}

/// Большая кнопка старт/пауза внизу экрана практики.
class _PlayButton extends StatelessWidget {
  const _PlayButton({required this.running, required this.color, required this.onTap, this.label});

  final bool running;
  final Color color;
  final VoidCallback onTap;
  final String? label;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor: color,
          foregroundColor: AppColors.onPrimary,
          minimumSize: const Size(200, 56),
          shape: const StadiumBorder(),
        ),
        onPressed: onTap,
        icon: Icon(running ? Icons.pause : Icons.play_arrow),
        label: Text(label ?? (running ? 'Pause' : 'Start'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      );
}

Widget _chips<T>({
  required List<T> values,
  required T selected,
  required String Function(T) label,
  required Color color,
  required ValueChanged<T>? onSelected,
}) =>
    Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      children: [
        for (final v in values)
          ChoiceChip(
            showCheckmark: false,
            label: Text(label(v)),
            selected: v == selected,
            selectedColor: color.withValues(alpha: 0.3),
            onSelected: onSelected == null ? null : (_) => onSelected(v),
          ),
      ],
    );

// ---------------------------------------------------------------------------
// Дыхание 4-7-8: круг растёт на вдохе, держится на задержке, сжимается на выдохе.
// ---------------------------------------------------------------------------

class BreathingPractice extends StatefulWidget {
  const BreathingPractice({super.key});

  @override
  State<BreathingPractice> createState() => _BreathingPracticeState();
}

class _BreathingPracticeState extends State<BreathingPractice> {
  static const _phases = [('Breathe in', 4), ('Hold', 7), ('Breathe out', 8)];
  static const _cycleOptions = [4, 6, 10];

  Timer? _timer;
  int _targetCycles = 4;
  int _cycle = 0; // завершённых циклов
  int _phase = 0;
  double _phaseElapsed = 0; // секунды внутри фазы
  int _activeMs = 0;
  bool _started = false;

  bool get _running => _timer != null;
  bool get _done => _cycle >= _targetCycles;

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _timer = null);
      return;
    }
    if (_done) _reset();
    if (!_started) {
      _started = true;
      context.read<SoundService>().cue('chime');
      HapticFeedback.lightImpact();
    }
    _timer = Timer.periodic(const Duration(milliseconds: 50), (_) => _tick());
    setState(() {});
  }

  void _tick() {
    setState(() {
      _activeMs += 50;
      _phaseElapsed += 0.05;
      if (_phaseElapsed >= _phases[_phase].$2) {
        _phaseElapsed = 0;
        _phase++;
        if (_phase == _phases.length) {
          _phase = 0;
          _cycle++;
        }
        if (_done) {
          _timer?.cancel();
          _timer = null;
          context.read<SoundService>().cue('bell');
          HapticFeedback.mediumImpact();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) finishPractice(context, type: 'breathe', seconds: _activeMs ~/ 1000);
          });
        } else {
          context.read<SoundService>().cue('chime');
          HapticFeedback.selectionClick();
        }
      }
    });
  }

  void _reset() {
    _cycle = 0;
    _phase = 0;
    _phaseElapsed = 0;
    _started = false;
  }

  /// Масштаб круга 0.45..1.0 по текущей фазе.
  double get _scale {
    final p = (_phaseElapsed / _phases[_phase].$2).clamp(0.0, 1.0);
    final eased = Curves.easeInOut.transform(p);
    return switch (_phase) {
      0 => 0.45 + 0.55 * eased,
      1 => 1.0,
      _ => 1.0 - 0.55 * eased,
    };
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = practiceStyle('breathe').color;
    final (label, len) = _phases[_phase];
    final left = math.max(1, (len - _phaseElapsed).ceil());
    return _PracticeFrame(
      type: 'breathe',
      onFinish: _started && _activeMs > 0
          ? () {
              _timer?.cancel();
              setState(() => _timer = null);
              finishPractice(context, type: 'breathe', seconds: _activeMs ~/ 1000);
            }
          : null,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Text(
            !_started ? 'Inhale 4 s · hold 7 s · exhale 8 s' : 'Cycle ${math.min(_cycle + 1, _targetCycles)} of $_targetCycles',
            style: const TextStyle(color: AppColors.textMuted, fontSize: 15),
          ),
          Expanded(
            child: Center(
              child: SizedBox(
                width: 300,
                height: 300,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: color.withValues(alpha: 0.25), width: 2),
                      ),
                    ),
                    Transform.scale(
                      scale: _started ? _scale : 0.45,
                      child: Container(
                        width: 300,
                        height: 300,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [
                            color.withValues(alpha: 0.85),
                            color.withValues(alpha: 0.25),
                          ]),
                          boxShadow: [BoxShadow(color: color.withValues(alpha: 0.35), blurRadius: 40)],
                        ),
                      ),
                    ),
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_started ? label : 'Ready',
                            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                        if (_started)
                          Text('$left', style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w300)),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!_started)
            _chips<int>(
              values: _cycleOptions,
              selected: _targetCycles,
              label: (v) => '$v cycles',
              color: color,
              onSelected: (v) => setState(() => _targetCycles = v),
            ),
          const SizedBox(height: 16),
          _PlayButton(running: _running, color: color, onTap: _toggle, label: _started && !_running ? 'Resume' : null),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Таймер с кольцом прогресса: общая основа для медитации и Pomodoro.
// ---------------------------------------------------------------------------

class _RingTimer extends StatelessWidget {
  const _RingTimer({required this.progress, required this.color, required this.center});

  final double progress;
  final Color color;
  final Widget center;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 280,
        height: 280,
        child: Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: progress,
                strokeWidth: 10,
                strokeCap: StrokeCap.round,
                color: color,
                backgroundColor: color.withValues(alpha: 0.15),
              ),
            ),
            center,
          ],
        ),
      );
}

class MeditationPractice extends StatefulWidget {
  const MeditationPractice({super.key});

  @override
  State<MeditationPractice> createState() => _MeditationPracticeState();
}

class _MeditationPracticeState extends State<MeditationPractice> with SingleTickerProviderStateMixin {
  static const _options = [3, 5, 10, 15, 20];
  int _minutes = 5;
  int _elapsed = 0; // секунды
  Timer? _timer;
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(seconds: 5))..repeat(reverse: true);

  bool get _running => _timer != null;
  int get _total => _minutes * 60;

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _timer = null);
      return;
    }
    if (_elapsed == 0) context.read<SoundService>().cue('bell');
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsed++);
      if (_elapsed >= _total) {
        _timer?.cancel();
        setState(() => _timer = null);
        context.read<SoundService>().cue('bell');
        HapticFeedback.mediumImpact();
        finishPractice(context, type: 'meditation', seconds: _elapsed);
      }
    });
    setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = practiceStyle('meditation').color;
    return _PracticeFrame(
      type: 'meditation',
      onFinish: _elapsed > 0
          ? () {
              _timer?.cancel();
              setState(() => _timer = null);
              finishPractice(context, type: 'meditation', seconds: _elapsed);
            }
          : null,
      child: Column(
        children: [
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text('Sit comfortably. Follow the light, let thoughts pass by.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textMuted, fontSize: 15)),
          ),
          Expanded(
            child: Center(
              child: _RingTimer(
                progress: _elapsed / _total,
                color: color,
                center: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) {
                    final t = _running ? Curves.easeInOut.transform(_pulse.value) : 0.0;
                    return Container(
                      width: 150 + 40 * t,
                      height: 150 + 40 * t,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color.withValues(alpha: 0.12 + 0.18 * t),
                      ),
                      child: Text(_mmss(_total - _elapsed),
                          style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w300)),
                    );
                  },
                ),
              ),
            ),
          ),
          _chips<int>(
            values: _options,
            selected: _minutes,
            label: (v) => '$v min',
            color: color,
            onSelected: _elapsed == 0 ? (v) => setState(() => _minutes = v) : null,
          ),
          const SizedBox(height: 16),
          _PlayButton(running: _running, color: color, onTap: _toggle,
              label: _elapsed > 0 && !_running ? 'Resume' : null),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

class FocusTimerPractice extends StatefulWidget {
  const FocusTimerPractice({super.key});

  @override
  State<FocusTimerPractice> createState() => _FocusTimerPracticeState();
}

class _FocusTimerPracticeState extends State<FocusTimerPractice> {
  static const _focusOptions = [15, 25, 50];
  int _focusMin = 25;
  static const _breakMin = 5;

  bool _onBreak = false;
  int _elapsed = 0; // секунды текущего отрезка
  int _focusTotal = 0; // секунды фокуса за всю практику — идут в дневник
  int _rounds = 0;
  Timer? _timer;

  bool get _running => _timer != null;
  int get _length => (_onBreak ? _breakMin : _focusMin) * 60;

  void _toggle() {
    if (_running) {
      _timer?.cancel();
      setState(() => _timer = null);
      return;
    }
    if (_elapsed == 0) context.read<SoundService>().cue('chime');
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() {
        _elapsed++;
        if (!_onBreak) _focusTotal++;
      });
      if (_elapsed >= _length) _switchPhase(auto: true);
    });
    setState(() {});
  }

  void _switchPhase({bool auto = false}) {
    _timer?.cancel();
    if (auto) {
      context.read<SoundService>().cue('bell');
      HapticFeedback.mediumImpact();
    }
    setState(() {
      _timer = null;
      if (!_onBreak) _rounds++;
      _onBreak = !_onBreak;
      _elapsed = 0;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = practiceStyle('timer');
    final color = _onBreak ? const Color(0xFF7EDC9A) : style.color;
    return _PracticeFrame(
      type: 'timer',
      onFinish: _focusTotal > 0
          ? () {
              _timer?.cancel();
              setState(() => _timer = null);
              finishPractice(context, type: 'timer', seconds: _focusTotal);
            }
          : null,
      child: Column(
        children: [
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(_onBreak ? 'Break: stand up, stretch, look away from the screen' : 'Focus on one task',
                textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, fontSize: 15)),
          ),
          const SizedBox(height: 4),
          Text('Rounds done: $_rounds', style: const TextStyle(color: AppColors.textMuted)),
          Expanded(
            child: Center(
              child: _RingTimer(
                progress: _elapsed / _length,
                color: color,
                center: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_onBreak ? 'BREAK' : 'FOCUS',
                        style: TextStyle(letterSpacing: 3, color: color, fontWeight: FontWeight.w700)),
                    Text(_mmss(_length - _elapsed),
                        style: const TextStyle(fontSize: 52, fontWeight: FontWeight.w300)),
                  ],
                ),
              ),
            ),
          ),
          if (!_onBreak)
            _chips<int>(
              values: _focusOptions,
              selected: _focusMin,
              label: (v) => '$v min',
              color: color,
              onSelected: _elapsed == 0 ? (v) => setState(() => _focusMin = v) : null,
            ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _PlayButton(running: _running, color: color, onTap: _toggle,
                  label: _elapsed > 0 && !_running ? 'Resume' : null),
              const SizedBox(width: 12),
              IconButton.outlined(
                tooltip: _onBreak ? 'Skip break' : 'Skip to break',
                onPressed: () => _switchPhase(),
                icon: const Icon(Icons.skip_next),
              ),
            ],
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Calm Canvas: свободное рисование пальцем.
// ---------------------------------------------------------------------------

class _Stroke {
  _Stroke(this.color, this.width);

  final Color color;
  final double width;
  final List<Offset> points = [];
}

class CanvasPractice extends StatefulWidget {
  const CanvasPractice({super.key});

  @override
  State<CanvasPractice> createState() => _CanvasPracticeState();
}

class _CanvasPracticeState extends State<CanvasPractice> {
  static const _palette = [
    Color(0xFFFFBC5C), Color(0xFFFF8E86), Color(0xFFB79CFF), Color(0xFF8EA8FF),
    Color(0xFF5CC8F5), Color(0xFF7EDC9A), Color(0xFFF5F1E8), Color(0xFF2A3657),
  ];
  static const _bg = Color(0xFF10172A);

  final _strokes = <_Stroke>[];
  final _opened = DateTime.now();
  Color _color = _palette.first;
  double _width = 8;
  bool _eraser = false;

  int get _seconds => DateTime.now().difference(_opened).inSeconds;

  @override
  Widget build(BuildContext context) {
    final accent = practiceStyle('canvas').color;
    return _PracticeFrame(
      type: 'canvas',
      onFinish: () => finishPractice(context, type: 'canvas', seconds: _seconds),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  color: _bg,
                  child: Stack(
                    children: [
                      if (_strokes.isEmpty)
                        const Center(
                          child: Text('Draw how you feel.\nNo rules, no right answers.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: AppColors.textMuted, fontSize: 16)),
                        ),
                      GestureDetector(
                        onPanStart: (d) => setState(() {
                          _strokes.add(_Stroke(_eraser ? _bg : _color, _eraser ? _width * 2.5 : _width)
                            ..points.add(d.localPosition));
                        }),
                        onPanUpdate: (d) => setState(() => _strokes.last.points.add(d.localPosition)),
                        child: CustomPaint(painter: _CanvasPainter(_strokes), size: Size.infinite),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Палитра
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                for (final c in _palette)
                  GestureDetector(
                    onTap: () => setState(() {
                      _color = c;
                      _eraser = false;
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: !_eraser && _color == c ? Colors.white : Colors.transparent, width: 3),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Eraser',
                  isSelected: _eraser,
                  selectedIcon: Icon(Icons.auto_fix_normal, color: accent),
                  icon: const Icon(Icons.auto_fix_off_outlined),
                  onPressed: () => setState(() => _eraser = !_eraser),
                ),
                const Icon(Icons.line_weight, color: AppColors.textMuted, size: 20),
                Expanded(
                  child: Slider(
                    min: 2,
                    max: 30,
                    value: _width,
                    activeColor: accent,
                    onChanged: (v) => setState(() => _width = v),
                  ),
                ),
                IconButton(
                  tooltip: 'Undo',
                  onPressed: _strokes.isEmpty ? null : () => setState(_strokes.removeLast),
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: 'Clear',
                  onPressed: _strokes.isEmpty ? null : () => setState(_strokes.clear),
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CanvasPainter extends CustomPainter {
  _CanvasPainter(this.strokes);

  final List<_Stroke> strokes;

  @override
  void paint(Canvas canvas, Size size) {
    for (final s in strokes) {
      final paint = Paint()
        ..color = s.color
        ..strokeWidth = s.width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;
      if (s.points.length == 1) {
        canvas.drawCircle(s.points.first, s.width / 2, paint..style = PaintingStyle.fill);
        continue;
      }
      final path = Path()..moveTo(s.points.first.dx, s.points.first.dy);
      for (var i = 1; i < s.points.length - 1; i++) {
        final mid = (s.points[i] + s.points[i + 1]) / 2;
        path.quadraticBezierTo(s.points[i].dx, s.points[i].dy, mid.dx, mid.dy);
      }
      path.lineTo(s.points.last.dx, s.points.last.dy);
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_CanvasPainter old) => true;
}
