// L6: unit-тесты офлайн-кэша и очереди синхронизации. Backend не нужен.
import 'package:flutter_test/flutter_test.dart';
import 'package:mental_reset/core/result.dart';
import 'package:mental_reset/data/cached_session_repository.dart';
import 'package:mental_reset/data/local_session_store.dart';
import 'package:mental_reset/data/session.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_remote.dart';

void main() {
  late FakeRemote remote;
  late LocalSessionStore store;
  late CachedSessionRepository repo;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    remote = FakeRemote()..db.addAll([sample('1', 'Утро'), sample('2', 'Вечер')]);
    store = LocalSessionStore();
    repo = CachedSessionRepository(remote, store);
  });

  List<MindfulSession> items(Result<List<MindfulSession>> r) => (r as Ok<List<MindfulSession>>).value;

  test('онлайн: список приходит с сервера и сохраняется в кэш', () async {
    final r = await repo.getAll();
    expect(items(r).map((s) => s.id), ['2', '1']);
    expect(repo.isOffline, isFalse);
    expect((await store.readList())!.length, 2);
    expect(repo.cachedAt, isNotNull);
  });

  test('офлайн: после удачной загрузки список берётся из кэша', () async {
    await repo.getAll();
    remote.offline = true;
    final r = await repo.getAll();
    expect(items(r).map((s) => s.title), ['Вечер', 'Утро']);
    expect(repo.isOffline, isTrue);
  });

  test('кэш переживает перезапуск приложения (новый экземпляр репозитория)', () async {
    await repo.getAll();
    remote.offline = true;
    final afterRestart = CachedSessionRepository(remote, LocalSessionStore());
    expect(items(await afterRestart.getAll()).length, 2);
  });

  test('офлайн без кэша — честная ошибка, а не пустой список', () async {
    remote.offline = true;
    final r = await repo.getAll();
    expect(r, isA<Err<List<MindfulSession>>>());
    expect((r as Err).offline, isTrue);
  });

  test('ошибка сервера (не сеть) не подменяется кэшем', () async {
    await repo.getAll();
    final r = await repo.getById('999'); // 404
    expect(r, isA<Err<MindfulSession>>());
    expect((r as Err).offline, isFalse);
  });

  test('офлайн-создание: локальный id и очередь; при связи — отправка и замена id', () async {
    await repo.getAll();
    remote.offline = true;

    final created = await repo.create(sample('', 'В метро'));
    final local = (created as Ok<MindfulSession>).value;
    expect(local.isLocal, isTrue);
    expect(repo.pendingIds, {local.id});
    expect(items(await repo.getAll()).first.title, 'В метро');

    remote.offline = false;
    final report = await repo.sync();
    expect(report.sent, 1);
    expect(report.left, 0);
    expect(repo.pendingIds, isEmpty);
    expect(remote.db.any((s) => s.title == 'В метро'), isTrue);

    final cached = (await store.readList())!;
    expect(cached.any((s) => s.isLocal), isFalse, reason: 'локальный id заменён серверным');
  });

  test('создать и удалить без сети — на сервер ничего не уходит', () async {
    await repo.getAll();
    remote.offline = true;
    final local = ((await repo.create(sample('', 'Черновик'))) as Ok<MindfulSession>).value;
    await repo.delete(local.id);
    expect(repo.pendingIds, isEmpty);

    remote.offline = false;
    remote.calls.clear();
    await repo.sync();
    expect(remote.calls.where((c) => c.startsWith('create')), isEmpty);
  });

  test('правка созданной офлайн записи меняет тело отложенного create', () async {
    remote.offline = true;
    final local = ((await repo.create(sample('', 'Было'))) as Ok<MindfulSession>).value;
    await repo.update(local.copyWith(title: 'Стало'));
    expect((await store.readOutbox()).single.session!.title, 'Стало');

    remote.offline = false;
    await repo.sync();
    expect(remote.db.last.title, 'Стало');
  });

  test('несколько правок офлайн схлопываются, удаление отменяет правки', () async {
    await repo.getAll();
    remote.offline = true;
    final s = remote.db.first;
    await repo.update(s.copyWith(durationMin: 20));
    await repo.update(s.copyWith(durationMin: 30));
    var outbox = await store.readOutbox();
    expect(outbox.length, 1);
    expect(outbox.single.session!.durationMin, 30);

    await repo.delete(s.id);
    outbox = await store.readOutbox();
    expect(outbox.single.type, PendingOpType.delete);

    remote.offline = false;
    final report = await repo.sync();
    expect(report.sent, 1);
    expect(remote.db.any((e) => e.id == s.id), isFalse);
  });

  test('getAll сначала отправляет очередь, потом читает актуальный список', () async {
    await repo.getAll();
    remote.offline = true;
    await repo.create(sample('', 'Офлайн'));

    remote.offline = false;
    final list = items(await repo.getAll());
    expect(list.where((s) => s.title == 'Офлайн').length, 1, reason: 'без дубликатов');
    expect(list.any((s) => s.isLocal), isFalse);
    expect(repo.isOffline, isFalse);
  });

  test('связь пропала посреди синхронизации — остаток очереди сохраняется', () async {
    await repo.getAll();
    remote.offline = true;
    await repo.create(sample('', 'A'));
    await repo.create(sample('', 'B'));

    final report = await repo.sync(); // всё ещё офлайн
    expect(report.sent, 0);
    expect(report.left, 2);
    expect((await store.readOutbox()).length, 2);
  });

  test('сервер отверг операцию (запись уже удалена) — она снимается с очереди', () async {
    await repo.getAll();
    remote.offline = true;
    await repo.update(remote.db.first.copyWith(title: 'правка'));
    remote.offline = false;
    remote.db.clear(); // кто-то удалил запись на сервере

    final report = await repo.sync();
    expect(report.dropped, 1);
    expect(repo.pendingIds, isEmpty);
  });

  test('офлайн-детали: запись отдаётся из кэша', () async {
    await repo.getAll();
    remote.offline = true;
    final r = await repo.getById('1');
    expect((r as Ok<MindfulSession>).value.title, 'Утро');
  });

  test('выход из аккаунта очищает кэш и очередь', () async {
    await repo.getAll();
    remote.offline = true;
    await repo.create(sample('', 'X'));
    await store.clear();
    expect(await store.readList(), isNull);
    expect(await store.readOutbox(), isEmpty);
  });
}
