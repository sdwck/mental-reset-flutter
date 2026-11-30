import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/api_client.dart';
import '../state/auth_model.dart';
import '../state/debug_settings.dart';
import '../state/sessions_model.dart';
import '../ui/theme.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        children: [
          // Consumer перестраивает только этот кусок, а не весь экран.
          Consumer<SessionsModel>(builder: (context, model, _) {
            final fav = model.favoritePractice;
            final favStyle = fav == null ? null : practiceStyle(fav);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    StatTile(value: '${model.items.length}', label: 'sessions', icon: Icons.auto_stories_outlined),
                    const SizedBox(width: 12),
                    StatTile(value: '${model.totalMinutes}', label: 'minutes', icon: Icons.timelapse),
                  ],
                ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: fav == null
                        ? const Icon(Icons.favorite_border)
                        : PracticeBadge(type: fav, size: 40),
                    title: const Text('Favorite practice'),
                    subtitle: Text(favStyle == null ? 'Appears after your first session' : favStyle.name),
                  ),
                ),
                const SectionTitle('SYNC'),
                Card(
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                    leading: Icon(model.isOffline ? Icons.cloud_off : Icons.cloud_done_outlined,
                        color: model.isOffline ? const Color(0xFFFFBC5C) : const Color(0xFF7EDC9A)),
                    title: Text(model.isOffline ? 'Offline: showing cached data' : 'Online'),
                    subtitle: Text('Unsynced changes: ${model.pendingCount}'),
                  ),
                ),
              ],
            );
          }),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                Consumer<DebugSettings>(
                  builder: (context, debug, _) => SwitchListTile(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    secondary: const Icon(Icons.wifi_off),
                    title: const Text('Offline mode'),
                    subtitle: const Text('Requests behave as if the network were down'),
                    value: debug.simulateFailure,
                    onChanged: (v) {
                      context.read<DebugSettings>().setSimulateFailure(v);
                      context.read<SessionsModel>().load(); // сразу показать эффект
                    },
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(Icons.dns_outlined),
                  title: const Text('Server'),
                  subtitle: Text(context.watch<ServerConfig>().url),
                ),
              ],
            ),
          ),
          const SectionTitle('ACCOUNT'),
          Card(
            child: ListTile(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              leading: const Icon(Icons.logout, color: Colors.redAccent),
              title: const Text('Sign out', style: TextStyle(color: Colors.redAccent)),
              subtitle: const Text('Local cache and sync queue will be cleared'),
              onTap: () async {
                final sessions = context.read<SessionsModel>();
                await context.read<AuthModel>().logout();
                sessions.reset();
              },
            ),
          ),
          const SizedBox(height: 24),
          const Center(
            child: Text('Mental Reset 1.0.0', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
          ),
        ],
      ),
    );
  }
}
