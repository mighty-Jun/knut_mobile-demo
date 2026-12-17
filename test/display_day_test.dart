import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/schedule/academic_schedule.dart';
import 'package:knut_mobile/data/sugang/sugang_models.dart';
import 'package:knut_mobile/data/timetable/class_changes.dart';
import 'package:knut_mobile/data/timetable/display_day.dart';

import 'support/course_fixture.dart';

/// 예시 수강내역 (과목코드·시간).
final _courses = [
  for (final (cd, nm, time) in const [
    ('D00101', '종합설계(I)', '(월 1A,1B,2A,2B,3A,3B)'),
    ('D00102', '네트워크개론', '(화 5A,5B,6A),(목 8A,8B,9A)'),
    ('D00103', '인공지능 응용', '(수 5A,5B,6A),(목 5A,5B,6A)'),
    ('D00104', '머신러닝', '(수 2A,2B,3A,3B),(목 2A,2B,3A,3B)'),
    ('D00105', '데이터베이스', '(월 5A,5B,6A,6B,7A,7B)'),
    ('D00106', '앱개발실습', '(화 8A,8B,9A),(수 6B,7A,7B)'),
    ('D00107', '진로설계', '(금 1A,1B,2A,2B,3A,3B)'),
  ])
    testCourse(cd, nm, time),
];

/// 실측 휴보강 (9/9 휴강 → 9/11 13:00~16:20 보강).
final _records = [
  for (final r in jsonDecode(
    File('test/fixtures/hyubogang_2026_2.json').readAsStringSync(),
  ) as List)
    HyubogangRecord((r as Map).cast<String, dynamic>()),
];

/// 홈페이지 2026 학사일정 (추석연휴 9/24~9/26 등).
final _events = parseAcademicEvents(
  jsonDecode(
    File('test/fixtures/academic_schedule_2026.json').readAsStringSync(),
  ) as List,
);

String? _holiday(DateTime d) {
  for (final e in _events) {
    if (e.isHoliday && e.covers(d)) return e.title;
  }
  return null;
}

DisplayDay _pick(DateTime now, {bool withRecords = true}) => pickDisplayDay(
  now: now,
  courses: _courses,
  changesOf: (d) =>
      buildDayChanges(records: withRecords ? _records : const [], day: d),
  holidayOf: _holiday,
);

void main() {
  test('수업이 남았으면 오늘', () {
    final p = _pick(DateTime(2026, 9, 14, 10)); // 월 10:00
    expect(p.day, DateTime(2026, 9, 14));
    expect(p.offset, 0);
  });

  test('마지막 수업이 끝나면 내일', () {
    // 월요일 마지막 = 데이터베이스 7B → 16:00
    expect(_pick(DateTime(2026, 9, 14, 15, 59)).offset, 0);
    final p = _pick(DateTime(2026, 9, 14, 16));
    expect(p.day, DateTime(2026, 9, 15));
    expect(p.offset, 1);
  });

  test('금요일 수업이 끝나면 주말을 건너뛰고 월요일', () {
    final p = _pick(DateTime(2026, 9, 18, 13), withRecords: false); // 금 13:00
    expect(p.day, DateTime(2026, 9, 21));
    expect(p.offset, 3);
    expect(p.skippedHolidays, isEmpty); // 주말은 휴일 목록이 아니다
  });

  test('보강이 있으면 보강이 끝날 때까지 오늘', () {
    // 9/11(금) 진로설계는 12:00 에 끝나지만 보강이 16:20 까지
    expect(_pick(DateTime(2026, 9, 11, 13)).day, DateTime(2026, 9, 11));
    expect(_pick(DateTime(2026, 9, 11, 16, 19)).offset, 0);
    expect(_pick(DateTime(2026, 9, 11, 16, 20)).day, DateTime(2026, 9, 14));
  });

  test('전부 휴강인 날도 건너뛰지 않는다 (휴강 표시가 정보다)', () {
    // 9/9(수) 앱개발실습만 정상, 나머지 휴강 → 수업 전이면 그날
    final p = _pick(DateTime(2026, 9, 9, 8));
    expect(p.day, DateTime(2026, 9, 9));
    expect(p.changes.cancelled, {'D00103', 'D00104'});
  });

  test('다음 날이 휴일이면 건너뛴다 — 추석연휴', () {
    // 9/23(수) 수업 끝 → 9/24~26 추석연휴, 27 일요일 → 9/28(월)
    final p = _pick(DateTime(2026, 9, 23, 18));
    expect(p.day, DateTime(2026, 9, 28));
    expect(p.offset, 5);
    expect(p.skippedHolidays, ['추석연휴']);
  });

  test('오늘이 휴일이면 오늘부터 건너뛴다', () {
    final p = _pick(DateTime(2026, 9, 24, 9)); // 추석연휴 첫날 아침
    expect(p.day, DateTime(2026, 9, 28));
  });

  test('휴일이 연달아 이름이 달라도 모두 남긴다 — 개천절·대체휴일', () {
    // 10/2(금) 수업 끝 → 10/3(토) 개천절, 10/4(일), 10/5(월) 대체휴일 → 10/6(화)
    final p = _pick(DateTime(2026, 10, 2, 13));
    expect(p.day, DateTime(2026, 10, 6));
    expect(p.skippedHolidays, ['개천절', '대체휴일']);
  });

  test('보여줄 날이 없으면(방학) 오늘', () {
    final p = pickDisplayDay(
      now: DateTime(2026, 7, 10, 12),
      courses: const [],
      changesOf: (_) => DayChanges.empty,
      holidayOf: (_) => null,
    );
    expect(p.day, DateTime(2026, 7, 10));
    expect(p.offset, 0);
  });
}
