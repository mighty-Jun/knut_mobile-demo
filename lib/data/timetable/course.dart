import 'package:flutter/material.dart';

/// 수업 시간 슬롯. KNUT 은 30분 단위(`0A`=08:00, `0B`=08:30, `1A`=09:00 …).
class ClassSlot {
  const ClassSlot(this.weekday, this.code);

  /// DateTime.weekday 규격 (월=1 … 일=7)
  final int weekday;

  /// `1A`, `5B` …
  final String code;

  int get _digit => int.parse(code[0]);
  bool get _isB => code.length > 1 && code[1].toUpperCase() == 'B';

  TimeOfDay get start => TimeOfDay(hour: 8 + _digit, minute: _isB ? 30 : 0);

  int get startMinutes => start.hour * 60 + start.minute;
  int get endMinutes => startMinutes + 30;

  Map<String, dynamic> toJson() => {'w': weekday, 'c': code};
  factory ClassSlot.fromJson(Map<String, dynamic> j) =>
      ClassSlot(j['w'] as int, j['c'] as String);
}

/// 시간표에 표시되는 하나의 수업 블록 (연속 슬롯 병합됨).
class TimetableBlock {
  const TimetableBlock({
    required this.course,
    required this.weekday,
    required this.startMinutes,
    required this.endMinutes,
  });

  final Course course;
  final int weekday;
  final int startMinutes;
  final int endMinutes;

  TimeOfDay get start =>
      TimeOfDay(hour: startMinutes ~/ 60, minute: startMinutes % 60);
  TimeOfDay get end =>
      TimeOfDay(hour: endMinutes ~/ 60, minute: endMinutes % 60);
}

/// 수강 과목 한 건.
class Course {
  const Course({
    required this.gwamokCd,
    required this.gwamokNm,
    required this.bunban,
    required this.corsGb,
    required this.professor,
    required this.room,
    required this.credits,
    required this.isuNm,
    required this.deptNm,
    required this.rawTime,
    required this.slots,
    required this.retake,
    this.totInwon = 0,
  });

  final String gwamokCd;
  final String gwamokNm;
  final String bunban; // 분반
  final String corsGb; // 과정구분
  final String professor;
  final String room;
  final int credits;
  final String isuNm; // 이수구분 (전공/교양…)
  final String deptNm; // 개설학과
  final String rawTime; // 수업시간 원문 `(월 1A,1B)`
  final List<ClassSlot> slots;
  final bool retake; // 재수강
  final int totInwon; // 총 수강인원

  /// 전자출결 강좌 매칭 키.
  String get attendKey => '$corsGb|$bunban|$gwamokCd';

  Map<String, dynamic> toJson() => {
    'cd': gwamokCd,
    'nm': gwamokNm,
    'bunban': bunban,
    'corsGb': corsGb,
    'prof': professor,
    'room': room,
    'credits': credits,
    'isu': isuNm,
    'dept': deptNm,
    'raw': rawTime,
    'slots': slots.map((s) => s.toJson()).toList(),
    'retake': retake,
    'inwon': totInwon,
  };

  factory Course.fromJson(Map<String, dynamic> j) => Course(
    gwamokCd: j['cd'] as String,
    gwamokNm: j['nm'] as String,
    bunban: j['bunban'] as String,
    corsGb: j['corsGb'] as String,
    professor: j['prof'] as String,
    room: j['room'] as String,
    credits: j['credits'] as int,
    isuNm: j['isu'] as String,
    deptNm: j['dept'] as String,
    rawTime: j['raw'] as String,
    slots: (j['slots'] as List)
        .map((e) => ClassSlot.fromJson((e as Map).cast<String, dynamic>()))
        .toList(),
    retake: j['retake'] as bool,
    totInwon: (j['inwon'] as int?) ?? 0,
  );
}

const _weekdayChars = ['월', '화', '수', '목', '금', '토', '일'];

/// `(월 1A,1B,2A),(목 8A,8B)` → 슬롯 목록.
List<ClassSlot> parseGanguiTime(String raw) {
  final out = <ClassSlot>[];
  final groups = RegExp(r'\(([^)]*)\)').allMatches(raw);
  for (final g in groups) {
    final body = g.group(1)!.trim();
    if (body.isEmpty) continue;
    final wdChar = body[0];
    final wd = _weekdayChars.indexOf(wdChar);
    if (wd < 0) continue;
    for (final m in RegExp(r'([0-9][ABab])').allMatches(body)) {
      out.add(ClassSlot(wd + 1, m.group(1)!.toUpperCase()));
    }
  }
  return out;
}

/// 같은 요일의 연속 슬롯을 블록으로 병합.
List<TimetableBlock> buildBlocks(List<Course> courses) {
  final blocks = <TimetableBlock>[];
  for (final c in courses) {
    final byDay = <int, List<ClassSlot>>{};
    for (final s in c.slots) {
      (byDay[s.weekday] ??= []).add(s);
    }
    byDay.forEach((wd, slots) {
      slots.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
      var runStart = slots.first.startMinutes;
      var runEnd = slots.first.endMinutes;
      for (final s in slots.skip(1)) {
        if (s.startMinutes <= runEnd) {
          runEnd = s.endMinutes;
        } else {
          blocks.add(
            TimetableBlock(
              course: c,
              weekday: wd,
              startMinutes: runStart,
              endMinutes: runEnd,
            ),
          );
          runStart = s.startMinutes;
          runEnd = s.endMinutes;
        }
      }
      blocks.add(
        TimetableBlock(
          course: c,
          weekday: wd,
          startMinutes: runStart,
          endMinutes: runEnd,
        ),
      );
    });
  }
  blocks.sort((a, b) {
    final d = a.weekday.compareTo(b.weekday);
    return d != 0 ? d : a.startMinutes.compareTo(b.startMinutes);
  });
  return blocks;
}
