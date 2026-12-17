import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/schedule/academic_schedule.dart';

/// `www.ut.ac.kr/prog/schedule/kor/1/schedule.do` 에 `rdate=2026`·`2027` 로
/// 받은 실제 응답 (2026-09-13).
List<AcademicEvent> _load(int year) => parseAcademicEvents(
  jsonDecode(
    File('test/fixtures/academic_schedule_$year.json').readAsStringSync(),
  ) as List,
);

AcademicEvent _find(List<AcademicEvent> list, String title) =>
    list.firstWhere((e) => e.title == title);

void main() {
  test('연 단위 응답 전체를 읽는다', () {
    final list = _load(2026);
    expect(list.length, 44);
    expect(list.first.title, '신정');
    expect(list.first.start, DateTime(2026, 1, 1));
    expect(list.last.title, '성탄절');
  });

  test('기간 일정 — 종료일 포함', () {
    final e = _find(_load(2026), '추석연휴');
    expect(e.start, DateTime(2026, 9, 24));
    expect(e.end, DateTime(2026, 9, 26));
    expect(e.isMultiDay, isTrue);
    expect(e.covers(DateTime(2026, 9, 26)), isTrue);
    expect(e.covers(DateTime(2026, 9, 27)), isFalse);
  });

  test('⚠ 종료일이 시작일보다 앞선 행(2027 설 연휴 월 오타)을 바로잡는다', () {
    final e = _find(_load(2027), '설 연휴');
    // 원본: 2027-02-06 ~ 2027-01-08
    expect(e.start, DateTime(2027, 2, 6));
    expect(e.end, DateTime(2027, 2, 8));
    expect(e.overlapsMonth(2027, 1), isFalse);
  });

  test('바로잡을 수 없으면 하루짜리로', () {
    final e = AcademicEvent.fromServer(const {
      'startDate': '2027-02-20',
      'endDate': '2027-01-08',
      'subject': 'x',
      'cntNo': 1,
    })!;
    expect(e.end, e.start);
  });

  test('못 읽는 행은 버린다', () {
    final list = parseAcademicEvents([
      {'startDate': null, 'endDate': '2026-01-01', 'subject': 'a'},
      {'startDate': '2026-01-01', 'endDate': '2026-01-01', 'subject': ' '},
      'garbage',
      {'startDate': '2026-01-02', 'subject': '종료일 없음'},
    ]);
    expect(list.length, 1);
    expect(list.single.end, DateTime(2026, 1, 2));
  });

  test('달 겹침', () {
    final list = _load(2026);
    final sep = list.where((e) => e.overlapsMonth(2026, 9)).toList();
    expect(sep.map((e) => e.title), ['제2학기 개강일(학기개시일)', '추석연휴', '수업일수 1/4']);
    final grades = _find(list, '성적입력기간'); // 6월과 12월에 같은 이름
    expect(grades.overlapsMonth(2026, 6), isTrue);
  });

  test('휴일 추정(색 구분용)', () {
    final list = _load(2026);
    for (final t in [
      '신정',
      '추석연휴',
      '개천절',
      '대체 휴일',
      '대체휴일',
      '성탄절',
      '개교기념일', // 학교 휴일 (사용자 확인)
    ]) {
      expect(_find(list, t).isHoliday, isTrue, reason: t);
    }
    for (final t in ['기말고사기간', '수업일수 1/4', '제2학기 개강일(학기개시일)', '동계방학']) {
      expect(_find(list, t).isHoliday, isFalse, reason: t);
    }
  });

  test('표시 문자열', () {
    final list = _load(2026);
    expect(fmtEventRange(_find(list, '추석연휴')), '9.24(목) ~ 9.26(토)');
    expect(fmtEventRange(_find(list, '제2학기 개강일(학기개시일)')), '9.1(화)');

    final chuseok = _find(list, '추석연휴');
    expect(ddayLabel(chuseok, DateTime(2026, 9, 13, 15)), 'D-11');
    expect(ddayLabel(chuseok, DateTime(2026, 9, 25)), '진행 중');
    expect(ddayLabel(chuseok, DateTime(2026, 9, 27)), '');
    expect(ddayLabel(_find(list, '수업일수 1/4'), DateTime(2026, 9, 30)), '오늘');
  });

  test('캐시 왕복', () {
    final before = _load(2027);
    final after = [
      for (final j in jsonDecode(
        jsonEncode([for (final e in before) e.toJson()]),
      ) as List)
        AcademicEvent.fromJson((j as Map).cast<String, dynamic>()),
    ];
    expect(after.length, before.length);
    for (var i = 0; i < before.length; i++) {
      expect(after[i].id, before[i].id);
      expect(after[i].title, before[i].title);
      expect(after[i].start, before[i].start);
      expect(after[i].end, before[i].end);
    }
  });
}
