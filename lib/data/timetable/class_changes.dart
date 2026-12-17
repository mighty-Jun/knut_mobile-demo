import '../sugang/sugang_models.dart';
import 'gyosi_code.dart';

/// 그날 시간표에 더해지는 보강 한 칸.
///
/// 휴보강 내역(`Hl0802Service`) 하나로 만든다. 보강 시각은 `BOGANG_GYOSI` 를
/// [decodeGyosi] 로 풀어서 얻는다 — 전자출결 회차의 `D_GYOSI` 와 전 학기 일치했다.
/// ⚠ 출결 회차의 `GYOSI` 는 **원래 수업 교시**다(보강 회차도 `102`). 섞지 말 것.
class MakeupClass {
  const MakeupClass({
    required this.gwamokCd,
    required this.gwamokNm,
    required this.room,
    this.startMinutes,
    this.endMinutes,
  });

  final String gwamokCd;
  final String gwamokNm;

  /// 휴보강 내역의 `HOSIL_NM_NO` (예 `실습실 (113)`).
  final String room;

  /// 자정부터 분. 교시 코드를 못 풀면 null — 보강 사실만 보인다.
  final int? startMinutes;
  final int? endMinutes;

  bool get timeKnown => startMinutes != null && endMinutes != null;
}

/// 하루치 휴보강 반영분.
class DayChanges {
  const DayChanges({this.makeups = const [], this.cancelled = const {}});

  final List<MakeupClass> makeups;

  /// 그날 휴강인 과목(`GWAMOK_CD`).
  final Set<String> cancelled;

  static const empty = DayChanges();
}

/// `20260911`.
String ymd8(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}'
    '${d.month.toString().padLeft(2, '0')}'
    '${d.day.toString().padLeft(2, '0')}';

String _col(HyubogangRecord r, String k) => '${r.raw[k] ?? ''}'.trim();

/// 휴보강 내역은 **교시 단위**로 행이 나뉜다(기계학습 = 2행). 과목별로 모아
/// 10분 이내로 붙은 교시는 한 칸으로 합친다 (14:30~15:20 + 15:30~16:20 → 14:30~16:20).
///
/// 보강일이 휴강일보다 앞설 수 있다(선보강). 날짜만 보고 판단하므로 상관없다.
DayChanges buildDayChanges({
  required List<HyubogangRecord> records,
  required DateTime day,
}) {
  final d = ymd8(day);
  final cancelled = {
    for (final r in records)
      if (_col(r, 'GANGUI_DT') == d) r.gwamokCd,
  };

  final byCourse = <String, HyubogangRecord>{};
  final times = <String, List<(int, int)>>{};
  final undecoded = <String>{};
  for (final r in records) {
    if (_col(r, 'BOGANG_DT') != d) continue;
    byCourse.putIfAbsent(r.gwamokCd, () => r);
    final t = decodeGyosi(_col(r, 'BOGANG_GYOSI'));
    if (t == null) {
      undecoded.add(r.gwamokCd);
    } else {
      (times[r.gwamokCd] ??= []).add((t.startMinutes, t.endMinutes));
    }
  }

  final makeups = <MakeupClass>[];
  for (final MapEntry(key: cd, value: r) in byCourse.entries) {
    final list = (times[cd] ?? <(int, int)>[])
      ..sort((a, b) => a.$1.compareTo(b.$1));
    for (final (start, end) in _merge(list)) {
      makeups.add(
        MakeupClass(
          gwamokCd: cd,
          gwamokNm: r.gwamokNm,
          room: r.hosil,
          startMinutes: start,
          endMinutes: end,
        ),
      );
    }
    if (undecoded.contains(cd)) {
      makeups.add(
        MakeupClass(gwamokCd: cd, gwamokNm: r.gwamokNm, room: r.hosil),
      );
    }
  }
  const unknown = 1 << 20; // 시각 모르는 칸은 맨 뒤
  makeups.sort(
    (a, b) => (a.startMinutes ?? unknown).compareTo(b.startMinutes ?? unknown),
  );
  return DayChanges(makeups: makeups, cancelled: cancelled);
}

List<(int, int)> _merge(List<(int, int)> sorted) {
  final out = <(int, int)>[];
  for (final t in sorted) {
    if (out.isNotEmpty && t.$1 - out.last.$2 <= 10) {
      final last = out.removeLast();
      out.add((last.$1, t.$2 > last.$2 ? t.$2 : last.$2));
    } else {
      out.add(t);
    }
  }
  return out;
}
