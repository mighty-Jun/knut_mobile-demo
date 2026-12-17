import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/now.dart';
import '../../data/schedule/academic_schedule.dart';
import '../../data/schedule/academic_schedule_repository.dart';
import '../../data/semester/semester.dart';
import '../../data/sugang/sugang_models.dart';
import '../../data/sugang/sugang_repository.dart';
import '../../data/timetable/class_changes.dart';
import '../../data/timetable/display_day.dart';
import '../../data/timetable/timetable_repository.dart';

export '../../common/now.dart' show debugNowOverride, minuteTickProvider;

/// 현재 학기 휴보강 내역.
final hyubogangRecordsProvider = FutureProvider<List<HyubogangRecord>>((
  ref,
) async {
  final sem = await ref.watch(currentSemesterProvider.future);
  final records = await ref
      .read(sugangRepositoryProvider)
      .hyubogang(sem.year, sem.hakgi);
  if (kDebugMode) debugPrint('[home] 휴보강 ${records.length}행');
  return records;
});

/// 홈 시간표 카드에 보여줄 날.
///
/// 휴일은 학사일정(홈페이지)에서 판단한다([AcademicEvent.isHoliday]). 아직 안
/// 불러왔으면 휴일 없이 계산했다가 불러오는 대로 다시 계산된다.
final homeDayProvider = Provider<DisplayDay>((ref) {
  final now = ref.watch(minuteTickProvider).valueOrNull ?? knutNow();
  final courses = ref.watch(coursesProvider).valueOrNull?.value ?? const [];
  final records = ref.watch(hyubogangRecordsProvider).valueOrNull ?? const [];

  final horizon = now.add(const Duration(days: 14));
  final events = <AcademicEvent>[
    for (final y in {now.year, horizon.year})
      ...?ref.watch(academicScheduleProvider(y)).valueOrNull?.value,
  ];

  return pickDisplayDay(
    now: now,
    courses: courses,
    changesOf: (d) => buildDayChanges(records: records, day: d),
    holidayOf: (d) {
      for (final e in events) {
        if (e.isHoliday && e.covers(d)) return e.title;
      }
      return null;
    },
  );
});
