import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/lock/app_lock.dart';
import '../lock/lock_screen.dart';

/// 하단 5칸: 홈 / 시간표 / 학사일정 / 도서관 / 통정시. 칸 번호 = 셸 브랜치 번호.
/// 성적은 홈에서 바로 볼 일이 드물어 통정시 탭(성적조회)으로 넘겼다.
/// 더보기는 탭이 아니라 앱바 우측 끝 버튼이고, 그 왼쪽에 모바일 학생증.

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const _tabs = [
    (icon: Icons.home_outlined, selected: Icons.home, label: '홈'),
    (
      icon: Icons.calendar_view_week_outlined,
      selected: Icons.calendar_view_week,
      label: '시간표',
    ),
    (icon: Icons.event_outlined, selected: Icons.event, label: '학사일정'),
    (
      icon: Icons.local_library_outlined,
      selected: Icons.local_library,
      label: '도서관',
    ),
    (icon: Icons.apps_outlined, selected: Icons.apps, label: '통정시'),
  ];

  /// 통정시 탭의 셸 브랜치 번호.
  static const _tisBranch = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lock = ref.watch(appLockProvider);
    // 1단계: 통정시 탭 자리에 잠금 화면. 아래 탭 바는 그대로라 다른 탭으로 갈 수 있다.
    final tisGate = shell.currentIndex == _tisBranch && lock.tisLocked;
    return Scaffold(
      body: tisGate
          ? LockScreen(
              title: '통합정보시스템',
              subtitle: '통정시를 열려면 인증해 주세요',
              onUnlocked: ref.read(appLockProvider.notifier).markUnlocked,
            )
          : shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) {
          shell.goBranch(i, initialLocation: i == shell.currentIndex);
        },
        destinations: [
          for (final t in _tabs)
            NavigationDestination(
              icon: Icon(t.icon),
              selectedIcon: Icon(t.selected),
              label: t.label,
            ),
        ],
      ),
    );
  }
}

/// 각 화면 공통 AppBar. 우측 끝에 `[학생증] [더보기]`.
class KnutAppBar extends ConsumerWidget implements PreferredSizeWidget {
  const KnutAppBar({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.titleSuffix,
    this.showStudentId = true,
    this.showMore = true,
  });

  final String title;

  /// 왼쪽 버튼. 없으면 기본(쌓인 화면이면 뒤로 화살표).
  final Widget? leading;
  final List<Widget>? actions;

  /// 제목 바로 오른쪽에 붙는 표식 (예: 학생증 자가 복구 경고).
  final Widget? titleSuffix;

  /// 학생증 아이콘을 보일지.
  ///
  /// 학생증 화면에서는 false — 자기 자신을 한 번 더 push 하지 않게.
  final bool showStudentId;

  /// 더보기 아이콘을 보일지. 더보기 화면에서는 false (자기 자신을 또 push 하지 않게).
  final bool showMore;

  /// 학생증·더보기 아이콘 크기. 기본(24)보다 키워 둘을 맞췄다.
  static const _iconSize = 28.0;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 탭 위에 쌓인 새 창(전자출결·성적·E-캠퍼스·학생증·더보기 …)에서는 둘 다
    // 숨긴다. 버튼은 탭 화면에만 둔다 — 창 위에 창을 계속 쌓지 않게.
    final pushed = ModalRoute.of(context)?.canPop ?? false;
    final studentId = showStudentId && !pushed;
    final more = showMore && !pushed;
    final suffix = [?titleSuffix];

    return AppBar(
      leading: leading,
      title: suffix.isEmpty
          ? Text(title)
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(title, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 6),
                ...suffix,
              ],
            ),
      // 학생증·더보기에 key 를 단다. 화면이 넣는 버튼(예: 학사일정 '오늘')이
      // 나타났다 사라지면 뒤 버튼이 앞 버튼의 자리(element)를 물려받아 방금 누른
      // 눌림 표시가 옆 버튼으로 옮겨 붙는다(실기 확인). key 로 자기 자리를 지킨다.
      actions: [
        ...?actions,
        if (studentId)
          IconButton(
            key: const ValueKey('appbar-student-id'),
            tooltip: '모바일 학생증',
            iconSize: _iconSize,
            icon: const Icon(Icons.qr_code_2),
            onPressed: () => context.push('/student-id'),
          ),
        if (more)
          IconButton(
            key: const ValueKey('appbar-more'),
            tooltip: '더보기',
            iconSize: _iconSize,
            icon: const Icon(Icons.menu),
            onPressed: () => context.push('/more'),
          ),
        const SizedBox(width: 4),
      ],
    );
  }
}
