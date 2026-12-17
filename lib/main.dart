import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'app/app.dart';
import 'app/local_data_wiper.dart';
import 'core/cache/cache_providers.dart';
import 'features/notify/local_notifier.dart';

/// 데모판: 로그인 없이 가상 사용자(데모 학생)의 예시 데이터로 바로 시작한다.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final dir = await getApplicationSupportDirectory();
  unawaited(purgeDownloads().catchError((Object _) {}));
  runApp(
    ProviderScope(
      overrides: [appDirProvider.overrideWithValue(dir)],
      child: const _Bootstrap(child: KnutApp()),
    ),
  );
}

class _Bootstrap extends ConsumerStatefulWidget {
  const _Bootstrap({required this.child});
  final Widget child;

  @override
  ConsumerState<_Bootstrap> createState() => _BootstrapState();
}

class _BootstrapState extends ConsumerState<_Bootstrap> {
  /// 앱으로 돌아오면 알림 계획을 다시 계산한다(날짜가 바뀌었을 수 있다).
  late final AppLifecycleListener _lifecycle = AppLifecycleListener(
    onResume: () => ref.invalidate(notificationPlanProvider),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle; // late 초기화
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(notificationSyncProvider);
    return widget.child;
  }
}
