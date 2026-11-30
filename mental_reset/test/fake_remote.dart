import 'package:mental_reset/core/result.dart';
import 'package:mental_reset/data/session.dart';
import 'package:mental_reset/data/session_repository.dart';

/// Поддельный «сервер» для unit-тестов L6: данные в памяти,
/// флаг offline имитирует обрыв сети (Err.offline), журнал вызовов — для проверок.
class FakeRemote implements SessionRepository {
  bool offline = false;
  final calls = <String>[];
  final db = <MindfulSession>[];
  int _next = 100;

  Result<T> _netErr<T>() => const Err('Нет связи', offline: true);

  @override
  Future<Result<List<MindfulSession>>> getAll({int page = 1, int pageSize = 20, String? query}) async {
    calls.add('getAll');
    if (offline) return _netErr();
    return Ok([...db.reversed]);
  }

  @override
  Future<Result<MindfulSession>> getById(String id) async {
    calls.add('getById $id');
    if (offline) return _netErr();
    for (final s in db) {
      if (s.id == id) return Ok(s);
    }
    return const Err('Не найдено (HTTP 404)');
  }

  @override
  Future<Result<MindfulSession>> create(MindfulSession draft) async {
    calls.add('create ${draft.title}');
    if (offline) return _netErr();
    final s = MindfulSession(
      id: '${_next++}',
      title: draft.title,
      practiceType: draft.practiceType,
      durationMin: draft.durationMin,
      notes: draft.notes,
      soundEnabled: draft.soundEnabled,
      createdAt: DateTime(2026, 12, 1, 10),
    );
    db.add(s);
    return Ok(s);
  }

  @override
  Future<Result<MindfulSession>> update(MindfulSession session) async {
    calls.add('update ${session.id}');
    if (offline) return _netErr();
    final i = db.indexWhere((s) => s.id == session.id);
    if (i < 0) return const Err('Не найдено (HTTP 404)');
    db[i] = session;
    return Ok(session);
  }

  @override
  Future<Result<void>> delete(String id) async {
    calls.add('delete $id');
    if (offline) return _netErr();
    final before = db.length;
    db.removeWhere((s) => s.id == id);
    return db.length < before ? const Ok(null) : const Err('Не найдено (HTTP 404)');
  }
}

MindfulSession sample(String id, String title, {int minutes = 10}) => MindfulSession(
      id: id,
      title: title,
      practiceType: 'breathe',
      durationMin: minutes,
      notes: '',
      soundEnabled: false,
      createdAt: DateTime(2026, 11, 30, 9),
    );
