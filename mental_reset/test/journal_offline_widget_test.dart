// L6: widget-тест — дневник показывает плашку офлайна и значок неотправленной записи.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mental_reset/data/cached_session_repository.dart';
import 'package:mental_reset/data/local_session_store.dart';
import 'package:mental_reset/screens/journal_screen.dart';
import 'package:mental_reset/state/sessions_model.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_remote.dart';

void main() {
  Future<SessionsModel> pumpJournal(WidgetTester tester, FakeRemote remote) async {
    final model = SessionsModel(CachedSessionRepository(remote, LocalSessionStore()));
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: model,
      child: const MaterialApp(home: JournalScreen()),
    ));
    await tester.runAsync(model.load);
    await tester.pump();
    return model;
  }

  testWidgets('онлайн: список без плашки', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final remote = FakeRemote()..db.add(sample('1', 'Утро'));
    await pumpJournal(tester, remote);

    expect(find.text('Утро'), findsOneWidget);
    expect(find.byKey(const Key('offline-banner')), findsNothing);
  });

  testWidgets('офлайн: данные из кэша, плашка и значок неотправленного', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final remote = FakeRemote()..db.add(sample('1', 'Утро'));
    final model = await pumpJournal(tester, remote);

    remote.offline = true;
    await tester.runAsync(() => model.add(sample('', 'Без сети')));
    await tester.runAsync(model.load);
    await tester.pump();

    expect(find.text('Утро'), findsOneWidget, reason: 'из кэша');
    expect(find.text('Без сети'), findsOneWidget);
    expect(find.byKey(const Key('offline-banner')), findsOneWidget);
    expect(find.textContaining('waiting to sync: 1'), findsOneWidget);
    expect(find.byIcon(Icons.cloud_upload_outlined), findsOneWidget);

    // Связь вернулась → «Синхронизировать» → плашка исчезает.
    remote.offline = false;
    await tester.runAsync(model.syncNow);
    await tester.pump();
    expect(find.byKey(const Key('offline-banner')), findsNothing);
    expect(remote.db.any((s) => s.title == 'Без сети'), isTrue);
  });
}
