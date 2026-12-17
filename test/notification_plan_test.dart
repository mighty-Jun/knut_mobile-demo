import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/notify/notification_plan.dart';
import 'package:knut_mobile/data/notify/notify_settings.dart';
import 'package:knut_mobile/data/schedule/academic_schedule.dart';
import 'package:knut_mobile/data/sugang/sugang_models.dart';
import 'package:knut_mobile/data/timetable/class_changes.dart';

import 'support/course_fixture.dart';

/// 예시 수강내역.
final _courses = [
  for (final (cd, nm, time, room) in const [
    ('D00101', '종합설계(I)', '(월 1A,1B,2A,2B,3A,3B)', '공학관 (225)'),
    ('D00102', '네트워크개론', '(화 5A,5B,6A),(목 8A,8B,9A)', '공학관 (113)'),
    ('D00103', '인공지능 응용', '(수 5A,5B,6A),(목 5A,5B,6A)', '공학관 (113)'),
    ('D00104', '머신러닝', '(수 2A,2B,3A,3B),(목 2A,2B,3A,3B)', '공학관 (113)'),
    ('D00105', '데이터베이스', '(월 5A,5B,6A,6B,7A,7B)', '공학관 (225)'),
    ('D00106', '앱개발실습', '(화 8A,8B,9A),(수 6B,7A,7B)', '공학관 (113)'),
    ('D00107', '진로설계', '(금 1A,1B,2A,2B,3A,3B)', '공학관 (101)'),
  ])
    testCourse(cd, nm, time, room: room),
];

final _records = [
  for (final r in jsonDecode(
    File('test/fixtures/hyubogang_2026_2.json').readAsStringSync(),
  ) as List)
    HyubogangRecord((r as Map).cast<String, dynamic>()),
];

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

List<PlannedNotification> _plan(DateTime now, NotifySettings s) =>
    planNotifications(
      now: now,
      settings: s,
      courses: _courses,
      changesOf: (d) => buildDayChanges(records: _records, day: d),
      holidayOf: _holiday,
    );

void main() {
  test('기본 설정 = 오늘 일정 8시만', () {
    // 9/13(일) 저녁 → 월~금 5일치 (주말은 수업이 없어 알리지 않는다)
    final p = _plan(DateTime(2026, 9, 13, 20), const NotifySettings());
    expect(p.every((n) => n.kind == NotificationKind.todayBriefing), isTrue);
    expect(p.length, 5);
    expect(p.first.at, DateTime(2026, 9, 14, 8));
    expect(p.first.title, '9월 14일 (월)');
    expect(p.first.body, '오늘은 수업 2개가 있어요 · 첫 수업 09:00 종합설계(I)');
  });

  test('전부 끄면 아무것도 없다', () {
    final off = const NotifySettings(todayBriefingHour: null);
    expect(off.anyOn, isFalse);
    expect(_plan(DateTime(2026, 9, 13, 20), off), isEmpty);
  });

  test('이미 지난 시각은 뺀다', () {
    final p = _plan(DateTime(2026, 9, 14, 8, 30), const NotifySettings());
    expect(p.first.at, DateTime(2026, 9, 15, 8));
  });

  test('수업 알림 — 보강은 (보강) 표시와 휴보강 장소로', () {
    final s = const NotifySettings(
      todayBriefingHour: null,
      classReminderMinutes: 10,
    );
    final p = _plan(
      DateTime(2026, 9, 11, 7),
      s,
    ).where((n) => n.at.day == 11).toList();
    expect(p.map((n) => (n.at.hour, n.at.minute, n.title)), [
      (8, 50, '진로설계'),
      (12, 50, '인공지능 응용 (보강)'),
      (14, 20, '머신러닝 (보강)'),
    ]);
    expect(p[0].body, '09:00에 공학관 (101)에서 수업이 시작해요');
    expect(p[1].body, '13:00에 실습실 (113)에서 수업이 시작해요');
  });

  test('휴강한 날 — 휴강 수업은 알리지 않고 브리핑에 휴강 수를 적는다', () {
    final s = const NotifySettings(classReminderMinutes: 10);
    final p = _plan(
      DateTime(2026, 9, 9, 7),
      s,
    ).where((n) => n.at.day == 9).toList();
    expect(p.first.kind, NotificationKind.todayBriefing);
    expect(p.first.body, '오늘은 수업 1개가 있어요 (휴강 2개) · 첫 수업 14:30 앱개발실습');
    final reminders = p.where((n) => n.kind == NotificationKind.classReminder);
    expect(reminders.map((n) => n.title), ['앱개발실습']);
  });

  test('내일 일정 — 전날 저녁에, 휴일 앞에서는 알리지 않는다', () {
    final s = const NotifySettings(
      todayBriefingHour: null,
      tomorrowBriefingHour: 21,
    );
    // 9/23(수) 낮: 9/24~26 추석연휴 → 다음 내일 알림은 9/27(일) 21시에 9/28(월) 것
    final p = _plan(DateTime(2026, 9, 23, 12), s);
    expect(p.first.at, DateTime(2026, 9, 27, 21));
    expect(p.first.title, '9월 28일 (월)');
    expect(p.first.body, startsWith('내일은 수업 2개가 있어요'));
  });
}
