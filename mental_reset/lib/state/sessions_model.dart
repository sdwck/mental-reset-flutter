import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../core/result.dart';
import '../data/cached_session_repository.dart';
import '../data/session.dart';
import '../data/session_repository.dart';

enum LoadStatus { loading, data, error }

/// Разделяемое состояние темы: список сессий.
/// Repository приходит через конструктор (внедрение зависимости).
class SessionsModel extends ChangeNotifier {
  SessionsModel(this._repo);

  final SessionRepository _repo;

  List<MindfulSession> _items = [];
  LoadStatus _status = LoadStatus.loading;
  String? _error;
  bool _syncing = false;

  /// Наружу — только read-only представление коллекции.
  UnmodifiableListView<MindfulSession> get items => UnmodifiableListView(_items);
  LoadStatus get status => _status;
  String? get error => _error;

  int get totalMinutes => _items.fold(0, (sum, s) => sum + s.durationMin);

  /// Сессии за последние 7 дней — для сводки на главном экране и в дневнике.
  List<MindfulSession> get _thisWeek {
    final from = DateTime.now().subtract(const Duration(days: 7));
    return _items.where((s) => s.createdAt.isAfter(from)).toList();
  }

  int get weekCount => _thisWeek.length;

  int get weekMinutes => _thisWeek.fold(0, (sum, s) => sum + s.durationMin);

  /// Самый частый тип практики или null, если сессий нет.
  String? get favoritePractice {
    if (_items.isEmpty) return null;
    final counts = <String, int>{};
    for (final s in _items) {
      counts[s.practiceType] = (counts[s.practiceType] ?? 0) + 1;
    }
    return (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  }

  // ---------- L6: офлайн-состояние (если репозиторий его поддерживает) ----------

  OfflineAware? get _offlineRepo => _repo is OfflineAware ? _repo as OfflineAware : null;

  /// Данные показаны из локального кэша, сервер недоступен.
  bool get isOffline => _offlineRepo?.isOffline ?? false;

  /// Когда список последний раз пришёл с сервера.
  DateTime? get cachedAt => _offlineRepo?.cachedAt;

  int get pendingCount => _offlineRepo?.pendingIds.length ?? 0;

  bool isPending(String id) => _offlineRepo?.pendingIds.contains(id) ?? false;

  bool get syncing => _syncing;

  MindfulSession? byId(String id) {
    for (final s in _items) {
      if (s.id == id) return s;
    }
    return null;
  }

  Future<void> load() async {
    _status = LoadStatus.loading;
    _error = null;
    notifyListeners();

    switch (await _repo.getAll()) {
      case Ok(:final value):
        _items = [...value];
        _status = LoadStatus.data;
      case Err(:final message):
        _error = message;
        _status = LoadStatus.error;
    }
    notifyListeners();
  }

  /// Кнопка «Синхронизировать»: отправить очередь и перечитать список.
  /// Список не скрывается индикатором загрузки — пользователь видит свои данные.
  Future<SyncReport?> syncNow() async {
    final repo = _offlineRepo;
    if (repo == null || _syncing) return null;
    _syncing = true;
    notifyListeners();
    final report = await repo.sync();
    if (await _repo.getAll() case Ok(:final value)) {
      _items = [...value];
      _status = LoadStatus.data;
    }
    _syncing = false;
    notifyListeners();
    return report;
  }

  /// Загрузка одной сессии — для экрана деталей (свои три состояния).
  Future<Result<MindfulSession>> fetch(String id) => _repo.getById(id);

  Future<Result<MindfulSession>> add(MindfulSession draft) async {
    final r = await _repo.create(draft);
    if (r case Ok(:final value)) {
      _items = [value, ..._items];
      notifyListeners();
    }
    return r;
  }

  Future<Result<MindfulSession>> edit(MindfulSession session) async {
    final r = await _repo.update(session);
    if (r case Ok(:final value)) {
      _items = [for (final s in _items) s.id == value.id ? value : s];
      notifyListeners();
    }
    return r;
  }

  Future<Result<void>> remove(String id) async {
    final r = await _repo.delete(id);
    if (r is Ok) {
      _items = _items.where((s) => s.id != id).toList();
      notifyListeners();
    }
    return r;
  }

  /// Выход: список предыдущего пользователя не должен остаться в памяти.
  void reset() {
    _items = [];
    _status = LoadStatus.loading;
    _error = null;
    notifyListeners();
  }
}
