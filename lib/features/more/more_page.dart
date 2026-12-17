import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/local_data_wiper.dart';
import '../../core/demo/demo_profile.dart';
import '../../core/external_app.dart';
import '../../core/lock/app_lock.dart';
import '../lock/app_lock_settings_page.dart';
import '../shell/app_shell.dart';

class MorePage extends ConsumerWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: const KnutAppBar(title: '더보기', showMore: false),
      body: ListView(
        children: [
          const ListTile(
            leading: CircleAvatar(child: Icon(Icons.person)),
            title: Text(DemoProfile.name),
            subtitle: Text('데모 계정 · 예시 데이터로 동작합니다'),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: const Text('제증명 발급'),
            subtitle: const Text('Certpia 앱으로 연결'),
            trailing: const Icon(Icons.open_in_new, size: 20),
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              final r = await openExternalApp(certpiaApp);
              if (r == ExternalOpenResult.failed) {
                messenger.showSnackBar(
                  const SnackBar(content: Text('Certpia 앱이나 스토어를 열지 못했습니다')),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.notifications_outlined),
            title: const Text('알림 설정'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/notify'),
          ),
          ListTile(
            leading: const Icon(Icons.lock_outline),
            title: const Text('앱 잠금'),
            subtitle: Text(
              lockLevelLabel(ref.watch(appLockProvider).config.level),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => context.push('/settings/lock'),
          ),
          const Divider(),
          ListTile(
            leading: Icon(
              Icons.restart_alt,
              color: Theme.of(context).colorScheme.error,
            ),
            title: Text(
              '데모 데이터 초기화',
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            subtitle: const Text('캐시·알림·앱 잠금 설정을 지웁니다'),
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              await ref.read(appLockProvider.notifier).reset();
              await ref.read(localDataWiperProvider).wipe();
              messenger.showSnackBar(
                const SnackBar(content: Text('데모 데이터를 초기화했습니다')),
              );
            },
          ),
        ],
      ),
    );
  }
}
