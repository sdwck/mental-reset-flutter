import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/result.dart';
import '../data/session.dart';
import '../state/sessions_model.dart';
import '../ui/theme.dart';

/// Форма из L3, теперь связанная с моделью: валидный submit пишет через repository.
/// sessionId == null → создание, иначе → редактирование.
class SessionFormScreen extends StatefulWidget {
  const SessionFormScreen({super.key, this.sessionId, this.initialType});

  final String? sessionId;

  /// Практика, выбранная на главном экране (?type=...).
  final String? initialType;

  @override
  State<SessionFormScreen> createState() => _SessionFormScreenState();
}

class _SessionFormScreenState extends State<SessionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String? _practiceType;
  bool _soundEnabled = true;
  bool _saving = false; // эфемерное состояние формы
  MindfulSession? _editing;

  static const _quickDurations = [5, 10, 15, 25];

  @override
  void initState() {
    super.initState();
    final type = widget.initialType;
    if (type != null && practiceStyles.containsKey(type)) _practiceType = type;
    final id = widget.sessionId;
    if (id != null) {
      _editing = context.read<SessionsModel>().byId(id);
      final s = _editing;
      if (s != null) {
        _titleCtrl.text = s.title;
        _durationCtrl.text = '${s.durationMin}';
        _notesCtrl.text = s.notes;
        _practiceType = s.practiceType;
        _soundEnabled = s.soundEnabled;
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _durationCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final model = context.read<SessionsModel>();
    final draft = MindfulSession(
      id: _editing?.id ?? '',
      title: _titleCtrl.text.trim(),
      practiceType: _practiceType!,
      durationMin: int.parse(_durationCtrl.text),
      notes: _notesCtrl.text.trim(),
      soundEnabled: _soundEnabled,
      createdAt: _editing?.createdAt ?? DateTime.now(),
    );
    final r = _editing == null ? await model.add(draft) : await model.edit(draft);

    if (!mounted) return;
    setState(() => _saving = false);
    final messenger = ScaffoldMessenger.of(context);
    switch (r) {
      case Ok(:final value):
        messenger.showSnackBar(SnackBar(
            content: Text('✓ Сохранено: ${value.title} (+${value.durationMin} мин)')));
        context.pop();
      case Err(:final message):
        messenger.showSnackBar(SnackBar(
          content: Text('Ошибка: $message'),
          action: SnackBarAction(label: 'Повторить', onPressed: _submit),
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _practiceType == null ? AppColors.primary : practiceStyle(_practiceType!).color;
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing == null ? 'Новая сессия' : 'Редактирование',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            const SectionTitle('ПРАКТИКА'),
            // Выбор практики плитками вместо выпадающего списка; валидация через FormField.
            FormField<String>(
              initialValue: _practiceType,
              validator: (_) => _practiceType == null ? 'Выберите тип практики' : null,
              builder: (field) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: 2.6,
                    children: [
                      for (final e in practiceStyles.entries)
                        _PracticeOption(
                          style: e.value,
                          selected: _practiceType == e.key,
                          onTap: () {
                            setState(() => _practiceType = e.key);
                            field.didChange(e.key);
                          },
                        ),
                    ],
                  ),
                  if (field.hasError)
                    Padding(
                      padding: const EdgeInsets.only(top: 8, left: 4),
                      child: Text(field.errorText!,
                          style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
                    ),
                ],
              ),
            ),
            const SectionTitle('ОПИСАНИЕ'),
            TextFormField(
              controller: _titleCtrl,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(labelText: 'Название сессии', prefixIcon: Icon(Icons.title)),
              validator: (v) => (v == null || v.trim().length < 3)
                  ? 'Название обязательно (мин. 3 символа)'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _durationCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Длительность, минут (1–120)',
                prefixIcon: Icon(Icons.timer_outlined),
              ),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return (n == null || n < 1 || n > 120)
                    ? 'Укажите длительность от 1 до 120 мин'
                    : null;
              },
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final m in _quickDurations)
                  ChoiceChip(
                    showCheckmark: false,
                    label: Text('$m мин'),
                    selected: _durationCtrl.text == '$m',
                    selectedColor: accent.withValues(alpha: 0.25),
                    onSelected: (_) => setState(() => _durationCtrl.text = '$m'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Заметки и намерения',
                alignLabelWithHint: true,
              ),
              validator: (v) => (v == null || v.trim().length < 5)
                  ? 'Добавьте описание намерения (мин. 5 символов)'
                  : null,
            ),
            const SizedBox(height: 14),
            Card(
              child: SwitchListTile(
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                secondary: Icon(_soundEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined),
                title: const Text('Звуковое сопровождение'),
                value: _soundEnabled,
                onChanged: (v) => setState(() => _soundEnabled = v),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                  : const Text('Сохранить сессию'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PracticeOption extends StatelessWidget {
  const _PracticeOption({required this.style, required this.selected, required this.onTap});

  final PracticeStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? style.color.withValues(alpha: 0.22) : AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: selected ? style.color : AppColors.outline, width: selected ? 1.5 : 1),
          ),
          child: Row(
            children: [
              Icon(style.icon, color: style.color, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(style.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
              ),
              if (selected) Icon(Icons.check_circle, color: style.color, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
