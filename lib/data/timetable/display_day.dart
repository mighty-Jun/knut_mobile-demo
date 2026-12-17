import 'dart:math' as math;

import 'class_changes.dart';
import 'course.dart';

/// 홈 "오늘 시간표" 카드에 보여줄 날.
class DisplayDay {
  const DisplayDay({
    required this.day,
    required this.offset,
    required this.changes,
    this.skippedHolidays = const [],
  });

  /// 시각 없는 날짜.
  final DateTime day;

  /// 오늘부터 며칠 뒤인가 (0 = 오늘, 1 = 내일).
  final int offset;

  /// 그날의 휴강·보강.
  final DayChanges changes;

  /// 건너뛴 휴일 이름 (예 `추석연휴`). 중복 없이 만난 순서대로.
  final List<String> skippedHolidays;
}

/// 오늘 수업이 끝났으면 다음 날로, 휴일·수업 없는 날은 건너뛴다.
///
/// - 휴일: [holidayOf] 가 이름을 주면 건너뛴다.
/// - 수업 없는 날(주말 등): 건너뛴다 → 금요일 수업이 끝나면 월요일이 나온다.
/// - 전부 휴강인 날은 건너뛰지 **않는다** — 휴강 표시 자체가 알려줄 정보다.
/// - 오늘은 마지막 칸(휴강 칸·보강 포함)이 끝나기 전까지 오늘이다.
///
/// [maxDays] 안에 없으면(방학 등) 오늘을 돌려준다.
DisplayDay pickDisplayDay({
  required DateTime now,
  required List<Course> courses,
  required DayChanges Function(DateTime day) changesOf,
  required String? Function(DateTime day) holidayOf,
  int maxDays = 14,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final nowMinutes = now.hour * 60 + now.minute;
  final blocks = buildBlocks(courses);
  final skipped = <String>[];

  for (var i = 0; i <= maxDays; i++) {
    final d = DateTime(today.year, today.month, today.day + i);
    final holiday = holidayOf(d);
    if (holiday != null) {
      if (!skipped.contains(holiday)) skipped.add(holiday);
      continue;
    }
    final changes = changesOf(d);
    final ends = [
      for (final b in blocks)
        if (b.weekday == d.weekday) b.endMinutes,
      for (final m in changes.makeups) ?m.endMinutes,
    ];
    if (ends.isEmpty && changes.makeups.isEmpty) continue; // 수업 없는 날
    if (i == 0 && ends.isNotEmpty && nowMinutes >= ends.reduce(math.max)) {
      continue; // 오늘 수업 끝
    }
    return DisplayDay(
      day: d,
      offset: i,
      changes: changes,
      skippedHolidays: skipped,
    );
  }
  return DisplayDay(day: today, offset: 0, changes: changesOf(today));
}
