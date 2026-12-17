import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/lock/app_lock.dart';
import '../shell/app_shell.dart';
import 'lock_screen.dart';

String lockLevelLabel(LockLevel level) => switch (level) {
  LockLevel.none => '잠금 없음',
  LockLevel.tis => '통정시 잠금',
  LockLevel.app => '앱 잠금',
};

/// 더보기 › 앱 잠금.
class AppLockSettingsPage extends ConsumerStatefulWidget {
  const AppLockSettingsPage({super.key});

  @override
  ConsumerState<AppLockSettingsPage> createState() =>
      _AppLockSettingsPageState();
}

class _AppLockSettingsPageState extends ConsumerState<AppLockSettingsPage> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() job) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await job();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 단계 변경. PIN 이 이미 있으면 먼저 본인 확인(잠금을 낮추는 것을 막는다),
  /// 없으면 새 PIN 을 정하고 지문 사용 여부를 확인한다.
  Future<void> _changeLevel(LockLevel level) => _run(() async {
    final lock = ref.read(appLockProvider);
    if (level == lock.config.level) return;
    final ctrl = ref.read(appLockProvider.notifier);

    if (lock.config.hasPin) {
      final ok = await verifyIdentity(
        context,
        ref,
        reason: '잠금 설정을 바꾸려면 인증해 주세요',
      );
      if (!ok) return;
      await ctrl.setLevel(level);
      return;
    }
    if (level == LockLevel.none) return;

    final pin = await PinSetupScreen.open(context);
    if (pin == null) return;
    bool? biometric;
    if (lock.biometricAvailable) {
      biometric = await ctrl.verifyBiometric(
        reason: '잠금 해제에 ${biometricLabel()}을 사용하려면 인증해 주세요',
      );
    }
    await ctrl.setLevel(level, newPin: pin, biometric: biometric);
  });

  Future<void> _toggleBiometric(bool on) => _run(() async {
    final ctrl = ref.read(appLockProvider.notifier);
    if (on) {
      final ok = await ctrl.verifyBiometric(
        reason: '잠금 해제에 ${biometricLabel()}을 사용하려면 인증해 주세요',
      );
      if (!ok) return;
    }
    await ctrl.setBiometric(on);
  });

  Future<void> _changePin() => _run(() async {
    final ok = await verifyIdentity(context, ref, reason: 'PIN을 바꾸려면 인증해 주세요');
    if (!ok || !mounted) return;
    final pin = await PinSetupScreen.open(context);
    if (pin == null) return;
    await ref.read(appLockProvider.notifier).changePin(pin);
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('PIN을 바꿨어요')));
    }
  });

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    final theme = Theme.of(context);
    final level = lock.config.level;

    Widget option(LockLevel l, String subtitle) => RadioListTile<LockLevel>(
      value: l,
      enabled: !_busy,
      title: Text(lockLevelLabel(l)),
      subtitle: Text(subtitle),
    );

    return Scaffold(
      appBar: const KnutAppBar(title: '앱 잠금'),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              '잠금 단계',
              style: theme.textTheme.titleSmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          RadioGroup<LockLevel>(
            groupValue: level,
            onChanged: (v) {
              if (v != null && !_busy) _changeLevel(v);
            },
            child: Column(
              children: [
                option(LockLevel.none, '인증 없이 앱을 사용해요'),
                option(LockLevel.tis, '통정시 탭을 열 때 인증해요'),
                option(LockLevel.app, '앱을 켤 때 인증해요'),
              ],
            ),
          ),
          if (level != LockLevel.none) ...[
            const Divider(height: 32),
            SwitchListTile(
              title: Text(biometricLabel()),
              subtitle: Text(
                lock.biometricAvailable
                    ? 'PIN 대신 지문이나 얼굴로 풀어요'
                    : '기기에 등록된 생체 정보가 없어요',
              ),
              value: lock.canUseBiometric,
              onChanged: _busy || !lock.biometricAvailable
                  ? null
                  : _toggleBiometric,
            ),
            ListTile(
              title: const Text('PIN 변경'),
              trailing: const Icon(Icons.chevron_right),
              onTap: _busy ? null : _changePin,
            ),
          ],
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
            child: Text(
              '· 다른 앱에 1분 넘게 다녀오면 다시 잠겨요.\n'
              '· PIN을 잊으면 잠금 화면에서 로그아웃해 초기화할 수 있어요.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
