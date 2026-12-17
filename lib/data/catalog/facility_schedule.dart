import '../timetable/course.dart';
import 'catalog_course.dart';

/// 강좌개설현황(`CatalogCourse`) 전체 목록에서 **강의실 하나**, **교수 한 명**의
/// 시간표만 뽑아낼 때 쓰는 헬퍼. `GANGUI_TIME_NM`/`GANGUISIL_NM`/`GYOSU_NM` 은
/// 팀티칭·복수강의실 강좌에서 콤마로 여러 값이 붙어 나온다(예: 교수 2명이 같이
/// 가르치는 강좌, 강의실이 학기 중 바뀌는 강좌). 실기 데이터로 확인됨(2026-09-22).

const _weekdayChars = ['월', '화', '수', '목', '금', '토', '일'];

/// `(월 1A,1B,2A),(목 8A)` → 그룹별 슬롯 리스트(원본 순서 유지).
/// `parseGanguiTime`(timetable/course.dart) 은 그룹을 합쳐 버려서, 그룹 순서와
/// 강의실 콤마 목록을 1:1로 맞춰야 하는 여기서는 못 쓴다.
List<List<ClassSlot>> _parseGroups(String raw) {
  final out = <List<ClassSlot>>[];
  for (final g in RegExp(r'\(([^)]*)\)').allMatches(raw)) {
    final body = g.group(1)!.trim();
    if (body.isEmpty) continue;
    final wd = _weekdayChars.indexOf(body[0]);
    if (wd < 0) continue;
    final slots = [
      for (final m in RegExp(r'([0-9][ABab])').allMatches(body))
        ClassSlot(wd + 1, m.group(1)!.toUpperCase()),
    ];
    if (slots.isNotEmpty) out.add(slots);
  }
  return out;
}

List<String> _splitCsv(String raw) => raw
    .split(',')
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toList();

Course _toCourse(CatalogCourse c, {List<ClassSlot>? slotsOverride}) => Course(
  gwamokCd: c.gwamokCd,
  gwamokNm: c.gwamokNm,
  bunban: c.bunban,
  corsGb: c.corsGb,
  professor: c.gyosuNm,
  room: c.roomNm,
  credits: int.tryParse(c.hakjeom) ?? 0,
  isuNm: c.isuNm,
  deptNm: c.hakgwaNm,
  rawTime: c.timeNm,
  slots: slotsOverride ?? parseGanguiTime(c.timeNm),
  retake: false,
  totInwon: c.sinchInwon,
);

/// 전체 강좌 중 지정 강의실을 쓰는 시간대만 모아 시간표 블록으로 만든다.
///
/// 강의실이 그룹별로 다른 강좌(`"IT관 (201), IT관 (217)"`)는 그룹 수와 강의실
/// 수가 같으면 순서대로 짝지어 해당 그룹만 포함시키고, 수가 안 맞으면(드묾)
/// 안전하게 강좌 전체 시간을 그 강의실에 포함시킨다 — 강의실 조회에서 실제
/// 수업을 누락시키는 쪽보다 과다 표시가 낫다고 판단.
List<TimetableBlock> roomBlocks(List<CatalogCourse> all, String room) {
  final matched = <Course>[];
  for (final c in all) {
    if (c.isClosed) continue;
    final rooms = _splitCsv(c.roomNm);
    if (!rooms.contains(room)) continue;
    final groups = _parseGroups(c.timeNm);
    if (groups.length == rooms.length) {
      final idx = rooms.indexOf(room);
      final onlyThisRoom = rooms.where((r) => r == room).length == 1;
      if (onlyThisRoom) {
        matched.add(_toCourse(c, slotsOverride: groups[idx]));
        continue;
      }
    }
    // 그룹/강의실 수가 안 맞거나 같은 강의실이 여러 그룹에 걸림 → 전체 포함.
    matched.add(_toCourse(c));
  }
  return buildBlocks(matched);
}

/// 전체 강좌 중 지정 교수가 담당하는 강좌를 모아 시간표 블록으로 만든다.
/// 팀티칭(`"강동엽,박광우"`)은 전체 시간이 두 교수 모두에게 그대로 잡힌다.
List<TimetableBlock> professorBlocks(List<CatalogCourse> all, String prof) {
  final matched = all
      .where((c) => !c.isClosed && _splitCsv(c.gyosuNm).contains(prof))
      .map(_toCourse)
      .toList();
  return buildBlocks(matched);
}

/// 자동완성용 — 개별 강의실 이름(콤마 분리·중복 제거·정렬).
List<String> distinctRooms(List<CatalogCourse> all) {
  final set = <String>{};
  for (final c in all) {
    if (c.isClosed) continue;
    set.addAll(_splitCsv(c.roomNm));
  }
  final list = set.toList()..sort();
  return list;
}

/// 자동완성용 — 개별 교수 이름(콤마 분리·중복 제거·정렬).
List<String> distinctProfessors(List<CatalogCourse> all) {
  final set = <String>{};
  for (final c in all) {
    if (c.isClosed) continue;
    set.addAll(_splitCsv(c.gyosuNm));
  }
  final list = set.toList()..sort();
  return list;
}

/// 지금 이 시간대에 걸린 블록 (강의실 사용 중 / 교수 강의 중 판정용).
TimetableBlock? blockAt(List<TimetableBlock> blocks, DateTime now) {
  final wd = now.weekday;
  final mins = now.hour * 60 + now.minute;
  for (final b in blocks) {
    if (b.weekday == wd && b.startMinutes <= mins && mins < b.endMinutes) {
      return b;
    }
  }
  return null;
}
