/// 교시 코드(`101`, `206`, `C03` …) → 시각.
///
/// TIS·전자출결이 공통으로 쓰는 코드다. **16진수가 아니라 종류 1글자 + 번호 2자리**.
/// 2022-1~2026-2 출결 회차 37조합(`GYOSI`/`D_GYOSI` ↔ `STT_TIME`·`END_TIME`·`SIGANPYO_NM`)
/// 전부로 확인했다.
///
/// 시간표 칸은 한 줄로 이어진다: `0A, 0B, 1A … 9B, 야1A, 야1B … `
/// - 주간 칸은 08:00 부터 30분씩
/// - 야간 `야NA` = 18:00 + (N-1)×55분, `야NB` = `야NA` + 30분
///
/// | 종류 | 길이 | 시작 칸 |
/// |---|---|---|
/// | `1NN` | 50분, 칸 2개 | `NA` (`101`~`109` 주간, `111`~ 야간 — `110` 은 없다) |
/// | `2NN` | 50분, 칸 2개 | `NB` |
/// | `A0N`·`B0N`·`C0N`·`D0N` … | 75분, 칸 3개 | `1A`·`1B`·`2A`·`2B` … 에서 3칸씩 |
///
/// 수업 길이는 50분과 75분 두 가지뿐이다. `D` 이후 글자는 실측이 없지만 같은 규칙
/// (한 글자마다 칸 하나씩 늦게 시작)으로 둔다.
class GyosiTime {
  const GyosiTime(this.startMinutes, this.endMinutes, this.slots);

  /// 자정부터 분.
  final int startMinutes;
  final int endMinutes;

  /// `['7B', '8A']`, `['야1A', '야1B', '야2A']`.
  final List<String> slots;
}

const _daySlots = 20; // 0A..9B

String _slotLabel(int i) {
  if (i < _daySlots) return '${i ~/ 2}${i.isEven ? 'A' : 'B'}';
  final j = i - _daySlots;
  return '야${j ~/ 2 + 1}${j.isEven ? 'A' : 'B'}';
}

int _slotStart(int i) {
  if (i < _daySlots) return 8 * 60 + 30 * i;
  final j = i - _daySlots;
  return 18 * 60 + (j ~/ 2) * 55 + (j.isOdd ? 30 : 0);
}

final _pattern = RegExp(r'^([12A-Z])(\d{2})$');

/// 풀 수 없는 코드면 null.
GyosiTime? decodeGyosi(String code) {
  final m = _pattern.firstMatch(code.trim().toUpperCase());
  if (m == null) return null;
  final kind = m.group(1)!;
  final n = int.parse(m.group(2)!);
  if (n < 1) return null;

  final int start;
  final int count;
  final int minutes;
  if (kind == '1' || kind == '2') {
    if (n == 10) return null;
    final period = n < 10 ? n : n - 1; // 9교시 다음이 야1(111)
    start = 2 * period + (kind == '2' ? 1 : 0);
    count = 2;
    minutes = 50;
  } else {
    start = 2 + (kind.codeUnitAt(0) - 'A'.codeUnitAt(0)) + 3 * (n - 1);
    count = 3;
    minutes = 75;
  }
  final s = _slotStart(start);
  return GyosiTime(s, s + minutes, [
    for (var i = start; i < start + count; i++) _slotLabel(i),
  ]);
}
