import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'data/api_client.dart';
import 'data/cached_session_repository.dart';
import 'data/http_session_repository.dart';
import 'data/local_session_store.dart';
import 'data/session_repository.dart';
import 'data/token_store.dart';
import 'router.dart';
import 'state/auth_model.dart';
import 'state/debug_settings.dart';
import 'state/sessions_model.dart';

/// Корень композиции. Единственное место, где выбирается реализация репозитория.
/// L4: MockSessionRepository; L5: HttpSessionRepository на собственном backend-е;
/// L6: CachedSessionRepository — офлайн-кэш и очередь поверх HTTP.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final debug = DebugSettings();
  final tokens = TokenStore();
  final store = LocalSessionStore();
  final server = ServerConfig();
  await server.load();
  late final AuthModel auth;
  final api = ApiClient(tokens,
      onUnauthorized: () => auth.expired(),
      simulateOffline: () => debug.simulateFailure,
      server: server);
  auth = AuthModel(api, tokens, onLogout: store.clear);
  await auth.restore(); // запуск → getString

  final SessionRepository repository =
      CachedSessionRepository(HttpSessionRepository(api), store);

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<DebugSettings>.value(value: debug),
        ChangeNotifierProvider<ServerConfig>.value(value: server),
        ChangeNotifierProvider<AuthModel>.value(value: auth),
        // Фабрика в create: модель создаётся один раз и сразу начинает загрузку.
        ChangeNotifierProvider(create: (_) => SessionsModel(repository)..load()),
      ],
      child: MentalResetApp(router: createRouter(auth)),
    ),
  );
}

class MentalResetApp extends StatelessWidget {
  const MentalResetApp({super.key, required this.router});

  final RouterConfig<Object> router;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Mental Reset',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1B2A4A),
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      routerConfig: router,
    );
  }
}
