import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/now.dart';
import '../../core/lock/app_lock.dart';
import 'lock_screen.dart';

/// 앱 전체를 감싸 2단계(앱 실행 시) 잠금을 덮는다. 앱 밖에 나갔다 온 시간도 잰다.
///
/// `MaterialApp.builder` 에 들어가므로 라우터(Navigator)보다 바깥이다. 앱
/// 전체에서 하나뿐인 생명주기 리스너라 잠금과 무관한 "복귀 시 갱신"(아래
/// `minuteTickProvider` 무효화)도 여기서 같이 한다 — 둘 다 딱 여기서만 필요하다.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    final ctrl = ref.read(appLockProvider.notifier);
    _lifecycle = AppLifecycleListener(
      onPause: ctrl.onPaused,
      onResume: () {
        ctrl.onResumed();
        // 백그라운드에 있는 동안은 `minuteTickProvider` 의 다음 틱까지 최대
        // 59초가 걸릴 수 있다 — 복귀 즉시 "지금" 을 다시 계산하게 무효화한다
        // (홈의 다음 수업 카드·시간표 현재시각 줄이 묵은 값으로 보이는 문제).
        ref.invalidate(minuteTickProvider);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lock = ref.watch(appLockProvider);
    return Stack(
      children: [
        widget.child,
        // 설정을 읽기 전: 2단계일 수 있으니 한순간도 내용을 보이지 않는다.
        if (!lock.ready)
          Positioned.fill(
            child: ColoredBox(color: Theme.of(context).colorScheme.surface),
          )
        else if (lock.appLocked)
          Positioned.fill(
            child: LockScreen(
              onUnlocked: ref.read(appLockProvider.notifier).markUnlocked,
            ),
          ),
      ],
    );
  }
}
