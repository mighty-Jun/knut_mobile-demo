/// 장학 섹션 모델 — 교내근로일지작성(`haksa/janghak/hn09`)만.
library;

String _s(Object? v) => v == null ? '' : '$v';
double _d(Object? v) => v == null ? 0 : (num.tryParse('$v')?.toDouble() ?? 0);

String fmtDate(Object? v) {
  final s = _s(v);
  if (s.length != 8) return s;
  return '${s.substring(0, 4)}-${s.substring(4, 6)}-${s.substring(6)}';
}

/// `1530` → `15:30`.
String fmtTime(Object? v) {
  final s = _s(v).padLeft(4, '0');
  if (s.length != 4) return _s(v);
  return '${s.substring(0, 2)}:${s.substring(2)}';
}

/// 학교가 위지윅으로 저장한 안내문에서 텍스트만.
///
/// 근로장학 모집안내(`ANNAE_SAHANG`)에는 한글 편집기가 남긴 `<!--[data-hwpjson]…-->`
/// 주석이 수 KB씩 박혀 있다. 태그만 걷어내면 그 JSON 이 본문으로 쏟아지므로
/// **주석을 먼저 지운다.**
String stripHtml(String html) => html
    .replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '')
    .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'</p>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'</div>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'</li>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]*>'), '')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&amp;', '&')
    .replaceAll('&quot;', '"')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('﻿', '')
    .replaceAll(RegExp(r'[ \t]+\n'), '\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

// ──────────────────── 교내근로일지작성 (7010303) ────────────────────

/// 근로장학생 배정 정보.
///
/// **이게 없으면 일지를 쓸 수 없다.** 원본도 이 조회가 비면
/// "교내 근로일지 입력 대상이 아닙니다"로 막는다. 저장 행의
/// `GEUNRO_BUSEO_CD` · `JANGHAK_CD` · `GYONAEOE_GB` · `HAKNYEON` 이 여기서 나온다.
class IljiBaejeong {
  const IljiBaejeong(this.raw);
  final Map<String, dynamic> raw;

  String get buseoCd => _s(raw['GEUNRO_BUSEO_CD']);
  String get buseoNm => _s(raw['GEUNRO_BUSEO_NM']);
  String get janghakCd => _s(raw['JANGHAK_CD']);
  String get janghakNm => _s(raw['JANGHAK_NM']);
  String get gyonaeoeGb => _s(raw['GYONAEOE_GB']);
  String get haknyeon => _s(raw['HAKNYEON']);
}

/// 근로 연월 선택지.
class GeunroWol {
  const GeunroWol(this.code, this.name);

  /// `202609`.
  final String code;

  /// `2026년 09월`.
  final String name;

  /// 조회·저장 파라미터 `GEUNRO_WOL` 은 이 코드 **6자리 그대로**다.
  /// 두 자리(`09`)로 주면 서버가 조용히 0행을 돌려준다.
  factory GeunroWol.fromRow(Map<String, dynamic> r) =>
      GeunroWol(_s(r['CODE']), _s(r['CD_NM']));
}

/// 근로일지 1건.
class IljiEntry {
  const IljiEntry(this.raw);
  final Map<String, dynamic> raw;

  String get wol => _s(raw['GEUNRO_WOL']);
  String get date => fmtDate(raw['GEUNRO_DT']);
  String get sttTime => fmtTime(raw['GEUNRO_STT_TIME']);
  String get endTime => fmtTime(raw['GEUNRO_END_TIME']);
  double get hours => _d(raw['GEUNRO_TIME']);
  String get naeyong => _s(raw['GEUNRO_NAEYONG']);

  /// 근무부서 담당자 확인. 확인된 뒤에는 수정·삭제가 막힌다.
  ///
  /// 원본은 `HWAKIN_GB != "0"` 을 확인으로 본다 — **`0` 만 미확인**이고
  /// 나머지 값은 전부 확인 처리다. `Y`/`1` 을 찾으면 안 된다.
  bool get confirmed => _s(raw['HWAKIN_GB']) != '0';

  /// 서버가 직접 내려 주는 수정 가능 여부(`N` 이면 5일 초과).
  /// 기기 시계로 따지는 [iljiEditable] 보다 이쪽이 정확하다.
  bool get updatable => _s(raw['UPDATE_YN']) != 'N';

  /// 삭제 전 원본이 거는 검사. 통과면 null.
  String? get deleteBlockReason {
    if (confirmed) return '확인처리된 내역은 삭제 할 수 없습니다.';
    if (!updatable) return '현재일 기준 5일 이내의 자료만 삭제 가능합니다.';
    return null;
  }
}

/// 일지 입력 규칙 검증. 원래 화면의 입력 규칙을 그대로 따른다.
///
/// [stt]·[end] 는 `HHmm` 4자리. 통과하면 null, 아니면 사용자에게 보일 문구.
String? validateIlji(String stt, String end) {
  final s = int.tryParse(stt), e = int.tryParse(end);
  if (s == null || e == null || stt.length != 4 || end.length != 4) {
    return '시작시간이 적합하지 않는 시간입니다.';
  }
  final sMin = (s ~/ 100) * 60 + s % 100;
  final eMin = (e ~/ 100) * 60 + e % 100;
  if (s % 100 != 0 && s % 100 != 30) return '30분 단위로만 입력이 가능합니다.';
  if (e % 100 != 0 && e % 100 != 30) {
    return '종료시간은 시작시간 기준으로 30분 단위로 입력가능합니다.';
  }
  if (s ~/ 100 > 23 || s % 100 > 59) return '시작시간이 적합하지 않는 시간입니다.';
  if (e ~/ 100 > 23 || e % 100 > 59) return '종료시간이 적합하지 않는 시간입니다.';
  // 점심시간은 근로로 치지 않는다 — 12:00~13:00 안쪽을 시각으로 못 준다.
  if ((sMin > 12 * 60 && sMin < 13 * 60) || (eMin > 12 * 60 && eMin < 13 * 60)) {
    return '시작시간과 종료시간은 12:00~13:00 사이 시간을 입력할 수 없습니다.';
  }
  if (sMin == eMin) return '입력 시작시간과 종료시간이 같을 수 없습니다.';
  if (sMin > eMin) return '입력 시작시간이 종료시간보다 빠를 수 없습니다.';
  if (iljiHours(stt, end) > 8) return '1일 근로시간은 8시간을 초과할 수 없습니다.';
  return null;
}

/// 점심시간(12:00~13:00)을 뺀 근로시간.
///
/// 안내문 그대로다 — `09:00~15:00` 을 넣으면 6시간이 아니라 **5시간**이다.
double iljiHours(String stt, String end) {
  final s = int.tryParse(stt), e = int.tryParse(end);
  if (s == null || e == null) return 0;
  var sMin = (s ~/ 100) * 60 + s % 100;
  var eMin = (e ~/ 100) * 60 + e % 100;
  if (eMin <= sMin) return 0;
  final lunch = _overlap(sMin, eMin, 12 * 60, 13 * 60);
  return (eMin - sMin - lunch) / 60.0;
}

int _overlap(int a1, int a2, int b1, int b2) {
  final lo = a1 > b1 ? a1 : b1;
  final hi = a2 < b2 ? a2 : b2;
  return hi > lo ? hi - lo : 0;
}

/// 현재일 기준 5일 이내만 입력·수정·삭제가 가능하다.
bool iljiEditable(DateTime day, {DateTime? now}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);
  final d = DateTime(day.year, day.month, day.day);
  final diff = today.difference(d).inDays;
  // 월이 바뀌면 이전 월은 손댈 수 없다(안내문 ※ 항목).
  if (d.year != today.year || d.month != today.month) return false;
  return diff >= 0 && diff <= 5;
}
