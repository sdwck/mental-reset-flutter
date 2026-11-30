import '../core/result.dart';
import 'local_session_store.dart';
import 'session.dart';
import 'session_repository.dart';

/// Итог одной синхронизации очереди.
class SyncReport {
  const SyncReport({required this.sent, required this.dropped, required this.left});

  final int sent; // успешно отправлено на сервер
  final int dropped; // сервер отверг (например, запись уже удалена) — операция снята
  final int left; // осталось в очереди (связь снова пропала)
}

/// То, что о репозитории нужно знать UI для офлайн-режима.
abstract interface class OfflineAware {
  /// Последнее обращение к серверу не удалось из-за сети — данные локальные.
  bool get isOffline;

  /// Время последнего успешного снимка списка с сервера.
  DateTime? get cachedAt;

  /// id записей с неотправленными изменениями.
  Set<String> get pendingIds;

  Future<SyncReport> sync();
}

/// L6: декоратор над любым SessionRepository (на практике — HTTP).
/// Онлайн: запросы идут на сервер, ответы сохраняются в локальный кэш.
/// Офлайн (Err.offline): чтение — из кэша, запись — в кэш и в очередь (outbox),
/// которая отправляется на сервер при следующей удачной связи.
/// Экраны и SessionsModel по-прежнему знают только интерфейс SessionRepository.
class CachedSessionRepository implements SessionRepository, OfflineAware {
  CachedSessionRepository(this._remote, this._store);

  final SessionRepository _remote;
  final LocalSessionStore _store;

  bool _offline = false;
  DateTime? _cachedAt;
  List<PendingOp>? _outboxCache;

  @override
  bool get isOffline => _offline;

  @override
  DateTime? get cachedAt => _cachedAt;

  @override
  Set<String> get pendingIds => {for (final o in _outboxCache ?? const <PendingOp>[]) o.id};

  Future<List<PendingOp>> _outbox() async => _outboxCache ??= await _store.readOutbox();

  Future<void> _saveOutbox(List<PendingOp> ops) async {
    _outboxCache = ops;
    await _store.writeOutbox(ops);
  }

  /// Изменение кэша без обновления времени снимка.
  Future<void> _mutateCache(List<MindfulSession> Function(List<MindfulSession>) f) async {
    final list = await _store.readList() ?? [];
    await _store.writeList(f(list), touchTime: false);
  }

  Future<void> _upsertCache(MindfulSession s, {String? replaceId}) => _mutateCache((list) {
        final key = replaceId ?? s.id;
        final i = list.indexWhere((e) => e.id == key);
        if (i < 0) return [s, ...list];
        return [...list]..[i] = s;
      });

  Future<void> _removeFromCache(String id) =>
      _mutateCache((list) => list.where((e) => e.id != id).toList());

  /// Наложить ещё не отправленные изменения на список с сервера.
  List<MindfulSession> _overlay(List<MindfulSession> list, List<PendingOp> ops) {
    var out = [...list];
    for (final op in ops) {
      switch (op.type) {
        case PendingOpType.create:
          out = [op.session!, ...out];
        case PendingOpType.update:
          out = [for (final s in out) s.id == op.id ? op.session! : s];
        case PendingOpType.delete:
          out = out.where((s) => s.id != op.id).toList();
      }
    }
    return out;
  }

  // ---------- чтение ----------

  @override
  Future<Result<List<MindfulSession>>> getAll({int page = 1, int pageSize = 20, String? query}) async {
    // Сначала пытаемся отправить накопленное: тогда сервер вернёт актуальный список.
    if ((await _outbox()).isNotEmpty) await sync();

    final r = await _remote.getAll(page: page, pageSize: pageSize, query: query);
    final firstPage = page == 1 && (query == null || query.isEmpty);
    switch (r) {
      case Ok(:final value):
        _offline = false;
        final shown = _overlay(value, await _outbox());
        if (firstPage) {
          await _store.writeList(shown);
          _cachedAt = await _store.savedAt();
        }
        return Ok(shown);
      case Err(offline: true):
        _offline = true;
        final cached = await _store.readList();
        if (cached == null) return r; // кэша нет — честная ошибка
        _cachedAt = await _store.savedAt();
        final q = query?.toLowerCase();
        return Ok(cached
            .where((s) => q == null || q.isEmpty || s.title.toLowerCase().contains(q))
            .skip((page - 1) * pageSize)
            .take(pageSize)
            .toList());
      case Err():
        return r; // 4xx/5xx не маскируем кэшем
    }
  }

  @override
  Future<Result<MindfulSession>> getById(String id) async {
    if (!id.startsWith(MindfulSession.localIdPrefix)) {
      final r = await _remote.getById(id);
      switch (r) {
        case Ok(:final value):
          _offline = false;
          // Есть неотправленная правка — показываем её (из кэша), а не серверную версию.
          if (pendingIds.contains(id)) break;
          await _upsertCache(value);
          return r;
        case Err(offline: true):
          _offline = true;
        case Err():
          return r;
      }
    }
    final cached = await _store.readList() ?? [];
    for (final s in cached) {
      if (s.id == id) return Ok(s);
    }
    return const Err('This session is not in the offline cache', offline: true);
  }

  // ---------- запись ----------

  @override
  Future<Result<MindfulSession>> create(MindfulSession draft) async {
    final r = await _remote.create(draft);
    switch (r) {
      case Ok(:final value):
        _offline = false;
        await _upsertCache(value);
        return r;
      case Err(offline: true):
        _offline = true;
        final now = DateTime.now();
        final local = MindfulSession(
          id: '${MindfulSession.localIdPrefix}${now.microsecondsSinceEpoch}',
          title: draft.title,
          practiceType: draft.practiceType,
          durationMin: draft.durationMin,
          notes: draft.notes,
          soundEnabled: draft.soundEnabled,
          createdAt: now,
        );
        await _upsertCache(local);
        await _saveOutbox([...await _outbox(), PendingOp(PendingOpType.create, local.id, session: local)]);
        return Ok(local);
      case Err():
        return r;
    }
  }

  @override
  Future<Result<MindfulSession>> update(MindfulSession session) async {
    if (session.isLocal) {
      // Запись ещё не на сервере: правим тело отложенного create.
      await _saveOutbox([
        for (final o in await _outbox())
          o.id == session.id ? PendingOp(PendingOpType.create, o.id, session: session) : o
      ]);
      await _upsertCache(session);
      return Ok(session);
    }
    final r = await _remote.update(session);
    switch (r) {
      case Ok(:final value):
        _offline = false;
        await _upsertCache(value);
        return r;
      case Err(offline: true):
        _offline = true;
        await _upsertCache(session);
        // Несколько правок подряд схлопываются в одну последнюю.
        await _saveOutbox([
          ...(await _outbox()).where((o) => !(o.id == session.id && o.type == PendingOpType.update)),
          PendingOp(PendingOpType.update, session.id, session: session),
        ]);
        return Ok(session);
      case Err():
        return r;
    }
  }

  @override
  Future<Result<void>> delete(String id) async {
    if (id.startsWith(MindfulSession.localIdPrefix)) {
      // Создана и удалена без сети: на сервер не отправляем ничего.
      await _saveOutbox((await _outbox()).where((o) => o.id != id).toList());
      await _removeFromCache(id);
      return const Ok(null);
    }
    final r = await _remote.delete(id);
    switch (r) {
      case Ok():
        _offline = false;
        await _removeFromCache(id);
        return r;
      case Err(offline: true):
        _offline = true;
        await _removeFromCache(id);
        await _saveOutbox([
          ...(await _outbox()).where((o) => o.id != id), // правки удаляемой записи не нужны
          PendingOp(PendingOpType.delete, id),
        ]);
        return const Ok(null);
      case Err():
        return r;
    }
  }

  // ---------- синхронизация ----------

  @override
  Future<SyncReport> sync() async {
    var ops = [...await _outbox()];
    var sent = 0, dropped = 0;
    while (ops.isNotEmpty) {
      final op = ops.first;
      final Result<Object?> r = switch (op.type) {
        PendingOpType.create => await _remote.create(op.session!),
        PendingOpType.update => await _remote.update(op.session!),
        PendingOpType.delete => await _remote.delete(op.id),
      };
      if (r case Err(offline: true)) {
        _offline = true;
        break; // связь пропала — остаток ждёт следующей попытки
      }
      if (r case Ok(:final value) when value is MindfulSession) {
        // create: локальный id заменяется серверным; update: серверная версия.
        await _upsertCache(value, replaceId: op.id);
        sent++;
      } else if (r is Ok) {
        sent++;
      } else {
        dropped++; // конфликт (например, 404): операция снимается
      }
      ops = ops.sublist(1);
      await _saveOutbox(ops);
    }
    if (ops.isEmpty && sent + dropped > 0) _offline = false;
    return SyncReport(sent: sent, dropped: dropped, left: ops.length);
  }
}
