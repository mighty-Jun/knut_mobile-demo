import '../schedule/academic_schedule.dart';

/// 999번은 **주말·공휴일·방학에 운행하지 않는다** (시간표 하단 안내,.
/// 운행하지 않으면 그 사유, 운행하면 null.
///
/// 휴일·방학은 학사일정에서 읽는다. 서버가 휴일 여부를 주지 않아 이름에 기대는
/// 추정이다([AcademicEvent.isHoliday]).
String? busClosedReason(DateTime day, List<AcademicEvent> events) {
  if (day.weekday == DateTime.saturday || day.weekday == DateTime.sunday) {
    return '주말';
  }
  for (final e in events) {
    if (e.isHoliday && e.covers(day)) return e.title;
  }
  if (_inVacation(day, events)) return '방학';
  return null;
}

/// 학사일정의 방학은 `하계방학`·`동계방학` **하루짜리 항목**이다(시작일만 있다).
/// 방학은 그날부터 다음 `개강일` 전날까지.
///
/// 다음 개강일을 모르면(내년 일정을 아직 못 받음) 방학 시작 후 [_fallbackDays]일까지만
/// 방학으로 본다 — 개강했는데 "방학이라 안 다닌다" 고 잘못 말하는 쪽이 더 나쁘다.
bool _inVacation(DateTime day, List<AcademicEvent> events) {
  AcademicEvent? vac;
  for (final e in events) {
    if (!e.title.contains('방학')) continue;
    if (e.start.isAfter(day)) continue;
    if (vac == null || e.start.isAfter(vac.start)) vac = e;
  }
  if (vac == null) return false;

  DateTime? open;
  for (final e in events) {
    if (!e.title.contains('개강')) continue;
    if (!e.start.isAfter(vac.start)) continue;
    if (open == null || e.start.isBefore(open)) open = e.start;
  }
  if (open != null) return day.isBefore(open);
  return day.difference(vac.start).inDays < _fallbackDays;
}

const _fallbackDays = 60;
