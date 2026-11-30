import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/auth_model.dart';
import '../state/debug_settings.dart';
import '../state/sessions_model.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Профиль')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Consumer перестраивает только этот кусок, а не весь экран.
          Consumer<SessionsModel>(
            builder: (context, model, _) => Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.insights),
                    title: Text('Сессий: ${model.items.length}'),
                    subtitle: Text('Время осознанности: ${model.totalMinutes} мин'),
                  ),
                  ListTile(
                    leading: Icon(model.isOffline ? Icons.cloud_off : Icons.cloud_done),
                    title: Text(model.isOffline ? 'Офлайн: данные из кэша' : 'Онлайн'),
                    subtitle: Text('Неотправленных изменений: ${model.pendingCount}'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Consumer<DebugSettings>(
            builder: (context, debug, _) => SwitchListTile(
              secondary: const Icon(Icons.wifi_off),
              title: const Text('Режим без сети'),
              subtitle: const Text('Запросы к серверу ведут себя как при обрыве связи'),
              value: debug.simulateFailure,
              onChanged: (v) {
                context.read<DebugSettings>().setSimulateFailure(v);
                context.read<SessionsModel>().load(); // сразу показать эффект
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.logout),
            title: const Text('Выйти'),
            subtitle: const Text('Локальный кэш и очередь будут очищены'),
            onTap: () async {
              final sessions = context.read<SessionsModel>();
              await context.read<AuthModel>().logout();
              sessions.reset();
            },
          ),
        ],
      ),
    );
  }
}
