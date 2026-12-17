import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/now.dart';
import '../../data/timetable/course.dart';
import '../../data/timetable/timetable_repository.dart';

class UpcomingClass {
  const UpcomingClass(this.block, {required this.isNow});
  final TimetableBlock block;
  final bool isNow; // 진행 중이면 true, 아니면 예정
}

/// "지금 / 다음 수업" — 홈 카드 + 전자출결 프리필용.
///
/// ⚠ `minuteTickProvider` 를 반드시 watch 해야 한다 — 안 그러면 시간표가 안
/// 바뀌는 한 다시 계산되지 않아서, 수업이 시작·종료해도 "지금/다음" 이 그대로
/// 굳어 있는다(2026-09-21 실사용에서 발견 — 특히 백그라운드에 있다가 돌아오면
/// 눈에 띔. `timetable/week_grid.dart` 의 `_NowLine` 은 처음부터 이렇게 돼 있었다).
final upcomingClassProvider = Provider<UpcomingClass?>((ref) {
  final blocks = ref.watch(timetableBlocksProvider).value;
  if (blocks == null || blocks.isEmpty) return null;

  final now = ref.watch(minuteTickProvider).valueOrNull ?? knutNow();
  final wd = now.weekday;
  final mins = now.hour * 60 + now.minute;

  // 오늘 진행 중
  for (final b in blocks) {
    if (b.weekday == wd && b.startMinutes <= mins && mins < b.endMinutes) {
      return UpcomingClass(b, isNow: true);
    }
  }
  // 오늘 남은 수업
  final todayLeft =
      blocks.where((b) => b.weekday == wd && b.startMinutes >= mins).toList()
        ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
  if (todayLeft.isNotEmpty) return UpcomingClass(todayLeft.first, isNow: false);

  // 다음 요일 첫 수업 (일주일 순환)
  for (var d = 1; d <= 7; d++) {
    final target = (wd + d - 1) % 7 + 1;
    final day = blocks.where((b) => b.weekday == target).toList()
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    if (day.isNotEmpty) return UpcomingClass(day.first, isNow: false);
  }
  return null;
});
