import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'session.dart';

/// Тип отложенной операции в очереди синхронизации.
enum PendingOpType { create, update, delete }

/// Изменение, сделанное без сети и ещё не отправленное на сервер (outbox).
class PendingOp {
  const PendingOp(this.type, this.id, {this.session});

  final PendingOpType type;
  final String id; // для create — локальный id вида local-...
  final MindfulSession? session; // для create/update — тело запроса

  Map<String, dynamic> toJson() => {
        'type': type.name,
        'id': id,
        if (session != null) 'session': session!.toCacheJson(),
      };

  factory PendingOp.fromJson(Map<String, dynamic> j) => PendingOp(
        PendingOpType.values.byName(j['type'] as String),
        j['id'] as String,
        session: j['session'] == null
            ? null
            : MindfulSession.fromJson(j['session'] as Map<String, dynamic>),
      );
}

/// L6: локальная персистентность на shared_preferences (Ch09).
/// Хранит три вещи: последний снимок списка сессий, время снимка и очередь
/// отложенных изменений. Объём данных темы маленький (десятки записей),
/// поэтому JSON в key-value хранилище достаточно и не нужна SQLite.
class LocalSessionStore {
  static const _listKey = 'cache_sessions_v1';
  static const _savedAtKey = 'cache_sessions_saved_at';
  static const _outboxKey = 'outbox_v1';

  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  /// null — кэша ещё нет (ни одной успешной загрузки).
  Future<List<MindfulSession>?> readList() async {
    final raw = (await _prefs).getString(_listKey);
    if (raw == null) return null;
    try {
      return [
        for (final e in jsonDecode(raw) as List) MindfulSession.fromJson(e as Map<String, dynamic>)
      ];
    } catch (_) {
      return null; // повреждённый кэш считаем отсутствующим
    }
  }

  Future<void> writeList(List<MindfulSession> items, {bool touchTime = true}) async {
    final p = await _prefs;
    await p.setString(_listKey, jsonEncode([for (final s in items) s.toCacheJson()]));
    if (touchTime) await p.setString(_savedAtKey, DateTime.now().toUtc().toIso8601String());
  }

  Future<DateTime?> savedAt() async {
    final raw = (await _prefs).getString(_savedAtKey);
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  Future<List<PendingOp>> readOutbox() async {
    final raw = (await _prefs).getString(_outboxKey);
    if (raw == null) return [];
    try {
      return [for (final e in jsonDecode(raw) as List) PendingOp.fromJson(e as Map<String, dynamic>)];
    } catch (_) {
      return [];
    }
  }

  Future<void> writeOutbox(List<PendingOp> ops) async {
    await (await _prefs).setString(_outboxKey, jsonEncode([for (final o in ops) o.toJson()]));
  }

  /// Выход из аккаунта: данные одного пользователя не должны остаться следующему.
  Future<void> clear() async {
    final p = await _prefs;
    await p.remove(_listKey);
    await p.remove(_savedAtKey);
    await p.remove(_outboxKey);
  }
}
