import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/lock/app_lock_gate.dart';
import 'router.dart';
import 'theme.dart';

class KnutApp extends ConsumerWidget {
  const KnutApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: '한국교통대 모바일',
      debugShowCheckedModeBanner: false,
      theme: knutTheme(Brightness.light),
      darkTheme: knutTheme(Brightness.dark),
      routerConfig: router,
      // 2단계 앱 잠금은 모든 화면 위에 덮는다.
      builder: (context, child) =>
          AppLockGate(child: child ?? const SizedBox.shrink()),
    );
  }
}
