import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/local_data_wiper.dart';
import '../../core/lock/app_lock.dart';

/// iOS 는 대부분 Face ID, Android 는 지문·얼굴이 섞여 있어 이름은 하나로 부른다.
String biometricLabel() => '생체 인증';

/// 아이콘만 플랫폼에 맞춘다: iOS 얼굴, Android 지문.
IconData biometricIcon() => defaultTargetPlatform == TargetPlatform.iOS
    ? Icons.face
    : Icons.fingerprint;

/// PIN 키패드 잠금 화면. 지문이 켜져 있으면 뜨자마자 지문 창을 띄운다.
///
/// 앱 전체 잠금(라우터 바깥)에서도 쓰이므로 Navigator 에 기대지 않는다 —
/// "PIN 을 잊었어요" 확인도 대화상자 대신 화면 안에서 처리한다.
class LockScreen extends ConsumerStatefulWidget {
  const LockScreen({
    super.key,
    required this.onUnlocked,
    this.title = '앱 잠금',
    this.subtitle = 'PIN 4자리를 입력해 주세요',
    this.autoBiometric = true,
    this.showForgot = true,
    this.onCancel,
  });

  final VoidCallback onUnlocked;
  final String title;
  final String subtitle;
  final bool autoBiometric;
  final bool showForgot;

  /// 있으면 왼쪽 위에 닫기 버튼 (설정 변경 전 확인처럼 쌓인 화면일 때).
  final VoidCallback? onCancel;

  @override
  ConsumerState<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends ConsumerState<LockScreen> {
  String _pin = '';
  String? _error;
  bool _busy = false;
  bool _confirmForgot = false;
  Timer? _cooldownTimer;

  @override
  void initState() {
    super.initState();
    if (widget.autoBiometric) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _biometric());
    }
    _startCooldownTicker();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    super.dispose();
  }

  /// 막혀 있는 동안 남은 초를 갱신한다.
  void _startCooldownTicker() {
    _cooldownTimer?.cancel();
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _biometric() async {
    final lock = ref.read(appLockProvider);
    if (!lock.canUseBiometric || _busy) return;
    _busy = true;
    final ok = await ref
        .read(appLockProvider.notifier)
        .verifyBiometric(reason: '${widget.title} 해제');
    _busy = false;
    if (ok && mounted) widget.onUnlocked();
  }

  Future<void> _digit(String d) async {
    if (_busy || _pin.length >= LockPolicy.pinLength) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length < LockPolicy.pinLength) return;

    _busy = true;
    final r = await ref.read(appLockProvider.notifier).verifyPin(_pin);
    _busy = false;
    if (!mounted) return;
    switch (r) {
      case PinResult.ok:
        widget.onUnlocked();
      case PinResult.wrong:
        HapticFeedback.heavyImpact();
        setState(() {
          _pin = '';
          _error =
              'PIN이 틀렸어요 (남은 횟수 ${ref.read(appLockProvider).attempts.remaining}번)';
        });
      case PinResult.blocked:
        HapticFeedback.heavyImpact();
        setState(() {
          _pin = '';
          _error = null;
        });
    }
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _forgot() async {
    await ref.read(appLockProvider.notifier).reset();
    await ref.read(localDataWiperProvider).wipe();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lock = ref.watch(appLockProvider);
    final now = DateTime.now();
    final blocked = lock.attempts.isBlocked(now);
    final wait = blocked
        ? lock.attempts.blockedUntil!.difference(now).inSeconds + 1
        : 0;

    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                const Spacer(flex: 2),
                Icon(
                  Icons.lock_outline,
                  size: 40,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(height: 16),
                Text(widget.title, style: theme.textTheme.titleLarge),
                const SizedBox(height: 6),
                Text(
                  widget.subtitle,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                PinDots(filled: _pin.length),
                const SizedBox(height: 16),
                SizedBox(
                  height: 20,
                  child: Text(
                    blocked ? '너무 많이 틀렸어요. $wait초 뒤에 다시 시도해 주세요' : _error ?? '',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
                const Spacer(flex: 3),
                PinPad(
                  enabled: !blocked,
                  onDigit: _digit,
                  onBackspace: _backspace,
                  leftAction: lock.canUseBiometric
                      ? IconButton(
                          tooltip: biometricLabel(),
                          iconSize: 30,
                          icon: Icon(biometricIcon()),
                          onPressed: _biometric,
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                if (widget.showForgot)
                  TextButton(
                    onPressed: () => setState(() => _confirmForgot = true),
                    child: const Text('PIN을 잊었어요'),
                  )
                else
                  const SizedBox(height: 48),
                const SizedBox(height: 12),
              ],
            ),
            if (widget.onCancel != null)
              Positioned(
                left: 4,
                top: 4,
                child: IconButton(
                  tooltip: '닫기',
                  icon: const Icon(Icons.close),
                  onPressed: widget.onCancel,
                ),
              ),
            if (_confirmForgot)
              Positioned.fill(
                child: ColoredBox(
                  color: Colors.black54,
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Card(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PIN을 잊으셨나요?',
                                style: theme.textTheme.titleMedium,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                '로그아웃하면 앱 잠금이 초기화돼요.\n'
                                '학번과 비밀번호로 다시 로그인해야 해요.',
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => _confirmForgot = false),
                                    child: const Text('취소'),
                                  ),
                                  TextButton(
                                    onPressed: _forgot,
                                    child: Text(
                                      '로그아웃',
                                      style: TextStyle(
                                        color: theme.colorScheme.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 새 PIN 을 두 번 입력받는다. 성공하면 PIN 을 돌려주며 닫힌다.
class PinSetupScreen extends StatefulWidget {
  const PinSetupScreen({super.key});

  static Future<String?> open(BuildContext context) => Navigator.of(context)
      .push<String>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => const PinSetupScreen(),
        ),
      );

  @override
  State<PinSetupScreen> createState() => _PinSetupScreenState();
}

class _PinSetupScreenState extends State<PinSetupScreen> {
  String _pin = '';
  String? _first;
  String? _error;

  void _digit(String d) {
    if (_pin.length >= LockPolicy.pinLength) return;
    setState(() {
      _pin += d;
      _error = null;
    });
    if (_pin.length < LockPolicy.pinLength) return;

    final first = _first;
    if (first == null) {
      setState(() {
        _first = _pin;
        _pin = '';
      });
    } else if (first == _pin) {
      Navigator.of(context).pop(_pin);
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _first = null;
        _pin = '';
        _error = 'PIN이 서로 달라요. 처음부터 다시 입력해 주세요';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('PIN 설정')),
      body: SafeArea(
        child: Column(
          children: [
            const Spacer(flex: 2),
            Text(
              _first == null ? '새 PIN 4자리를 입력해 주세요' : '한 번 더 입력해 주세요',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 28),
            PinDots(filled: _pin.length),
            const SizedBox(height: 16),
            SizedBox(
              height: 20,
              child: Text(
                _error ?? '',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ),
            const Spacer(flex: 3),
            PinPad(
              onDigit: _digit,
              onBackspace: () {
                if (_pin.isEmpty) return;
                setState(() => _pin = _pin.substring(0, _pin.length - 1));
              },
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

/// 설정을 바꾸기 전에 본인 확인. 지문이 되면 지문, 아니면 PIN 화면.
Future<bool> verifyIdentity(
  BuildContext context,
  WidgetRef ref, {
  required String reason,
}) async {
  final ctrl = ref.read(appLockProvider.notifier);
  if (ref.read(appLockProvider).canUseBiometric &&
      await ctrl.verifyBiometric(reason: reason)) {
    return true;
  }
  if (!context.mounted) return false;
  final ok = await Navigator.of(context).push<bool>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (c) => LockScreen(
        title: '본인 확인',
        subtitle: reason,
        autoBiometric: false,
        showForgot: false,
        onUnlocked: () => Navigator.of(c).pop(true),
        onCancel: () => Navigator.of(c).pop(false),
      ),
    ),
  );
  return ok ?? false;
}

class PinDots extends StatelessWidget {
  const PinDots({super.key, required this.filled});
  final int filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < LockPolicy.pinLength; i++)
          Container(
            width: 16,
            height: 16,
            margin: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < filled ? scheme.primary : null,
              border: Border.all(color: scheme.primary, width: 1.5),
            ),
          ),
      ],
    );
  }
}

/// 3×4 숫자 키패드. 왼쪽 아래 칸은 [leftAction](지문 버튼) 자리.
class PinPad extends StatelessWidget {
  const PinPad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.leftAction,
    this.enabled = true,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final Widget? leftAction;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget key(String d) => SizedBox(
      width: 80,
      height: 64,
      child: TextButton(
        onPressed: enabled ? () => onDigit(d) : null,
        style: TextButton.styleFrom(shape: const CircleBorder()),
        child: Text(d, style: theme.textTheme.headlineSmall),
      ),
    );
    Widget row(List<Widget> cells) =>
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: cells);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        children: [
          row([key('1'), key('2'), key('3')]),
          row([key('4'), key('5'), key('6')]),
          row([key('7'), key('8'), key('9')]),
          row([
            SizedBox(width: 80, height: 64, child: Center(child: leftAction)),
            key('0'),
            SizedBox(
              width: 80,
              height: 64,
              child: IconButton(
                tooltip: '지우기',
                icon: const Icon(Icons.backspace_outlined),
                onPressed: enabled ? onBackspace : null,
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
