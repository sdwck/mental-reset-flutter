import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/result.dart';
import '../data/session.dart';
import '../state/sessions_model.dart';
import '../ui/theme.dart';

/// Ручная запись в дневник (если практика была без приложения) и правка записи.
/// Только практика и минуты; заметка по желанию, название ставится само.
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
  final _durationCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String? _practiceType;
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
        _durationCtrl.text = '${s.durationMin}';
        _notesCtrl.text = s.notes;
        _practiceType = s.practiceType;
      }
    }
  }

  @override
  void dispose() {
    _durationCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  /// Своё название записи сохраняем, пока не сменили практику.
  String _autoTitle() {
    final e = _editing;
    if (e != null && e.practiceType == _practiceType) return e.title;
    return practiceStyle(_practiceType!).name;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final model = context.read<SessionsModel>();
    final draft = MindfulSession(
      id: _editing?.id ?? '',
      title: _autoTitle(),
      practiceType: _practiceType!,
      durationMin: int.parse(_durationCtrl.text),
      notes: _notesCtrl.text.trim(),
      soundEnabled: _editing?.soundEnabled ?? false,
      createdAt: _editing?.createdAt ?? DateTime.now(),
    );
    final r = _editing == null ? await model.add(draft) : await model.edit(draft);

    if (!mounted) return;
    setState(() => _saving = false);
    final messenger = ScaffoldMessenger.of(context);
    switch (r) {
      case Ok(:final value):
        messenger.showSnackBar(SnackBar(
            content: Text('✓ Saved: ${value.title} (+${value.durationMin} min)')));
        context.pop();
      case Err(:final message):
        messenger.showSnackBar(SnackBar(
          content: Text('Error: $message'),
          action: SnackBarAction(label: 'Retry', onPressed: _submit),
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _practiceType == null ? AppColors.primary : practiceStyle(_practiceType!).color;
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing == null ? 'Log a session' : 'Edit session',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
          children: [
            const SectionTitle('PRACTICE'),
            // Выбор практики плитками вместо выпадающего списка; валидация через FormField.
            FormField<String>(
              initialValue: _practiceType,
              validator: (_) => _practiceType == null ? 'Choose a practice' : null,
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
            const SectionTitle('HOW LONG'),
            TextFormField(
              controller: _durationCtrl,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Duration, minutes (1–120)',
                prefixIcon: Icon(Icons.timer_outlined),
              ),
              validator: (v) {
                final n = int.tryParse(v ?? '');
                return (n == null || n < 1 || n > 120)
                    ? 'Enter a duration from 1 to 120 min'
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
                    label: Text('$m min'),
                    selected: _durationCtrl.text == '$m',
                    selectedColor: accent.withValues(alpha: 0.25),
                    onSelected: (_) => setState(() => _durationCtrl.text = '$m'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notesCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Note (optional)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
                  : const Text('Save session'),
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
