// L6: время с сервера без пометки часового пояса считается UTC.
import 'package:flutter_test/flutter_test.dart';
import 'package:mental_reset/data/session.dart';

void main() {
  test('строка без Z трактуется как UTC', () {
    final t = MindfulSession.parseServerTime('2026-11-30T19:02:04.5482826');
    expect(t.isUtc, isFalse, reason: 'возвращается локальное время');
    expect(t.toUtc(), DateTime.utc(2026, 11, 30, 19, 2, 4, 548, 282));
  });

  test('строка с Z и со смещением разбирается как есть', () {
    expect(MindfulSession.parseServerTime('2026-11-30T19:02:04Z').toUtc(), DateTime.utc(2026, 11, 30, 19, 2, 4));
    expect(MindfulSession.parseServerTime('2026-11-30T21:02:04+02:00').toUtc(), DateTime.utc(2026, 11, 30, 19, 2, 4));
  });

  test('кэш: toCacheJson → fromJson сохраняет момент времени', () {
    final s = MindfulSession(
        id: '1', title: 'x', practiceType: 'breathe', durationMin: 5, notes: '', soundEnabled: false,
        createdAt: DateTime(2026, 11, 30, 21, 1));
    expect(MindfulSession.fromJson(s.toCacheJson()).createdAt, s.createdAt);
  });
}
