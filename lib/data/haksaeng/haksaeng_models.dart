/// 학생지원 섹션 모델 (`haksa/haksaeng/ht02`, `ht03`, `ht06`).
///
/// 주석의 한글은 화면 표의 머리글·라벨 이름이다.
library;

String _s(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => v == null ? 0 : (num.tryParse('$v')?.round() ?? 0);

String fmtDate(Object? v) {
  final s = _s(v);
  if (s.length < 8) return s;
  // 카드학생증의 SINCH_DT 는 `20250922000000` 처럼 시각까지 붙어 온다.
  return '${s.substring(0, 4)}-${s.substring(4, 6)}-${s.substring(6, 8)}';
}

/// 학교가 위지윅으로 저장한 안내문에서 텍스트만.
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

/// 공통 코드 / 콤보 항목. 상담교수처럼 `{CODE, DATA}` 만 오는 것도 받는다.
class HsCode {
  const HsCode(this.code, this.name);
  final String code;
  final String name;

  factory HsCode.fromRow(Map<String, dynamic> r) {
    final nm = _s(r['CD_NM']).isEmpty ? _s(r['DATA']) : _s(r['CD_NM']);
    return HsCode(_s(r['CODE']), nm);
  }
}

// ───────────────────────── 상담신청 (7010701) ─────────────────────────

/// 상담 영역. 원본은 코드 목록이 아니라 **체크박스 7개**다.
///
/// 데이터셋 `ds_sangdamSinch` 에는 `HAKGYO_YN`(학교) 컬럼도 있지만 화면에
/// 대응하는 체크박스가 없다 — 쓰이지 않는 잔재라 앱도 다루지 않는다.
enum SangdamYeongyeok {
  hakeop('HAKEOP_YN', '학업'),
  jinro('JINRO_YN', '진로'),
  sinsang('SINSANG_YN', '신상'),
  eohak('EOHAK_YN', '어학'),
  chwichangeop('CHWICHANGEOP_YN', '취·창업'),
  simri('SIMRI_YN', '심리'),
  etc('ETC_YN', '기타');

  const SangdamYeongyeok(this.column, this.label);
  final String column;
  final String label;
}

/// 희망일자 판정.
///
/// **경고 문구를 앱이 만들지 않는다.** 서버가 날짜와 공휴일 이름까지 넣어
/// 완성된 문장을 준다 — `2026년10월03일은 개천절입니다.` + 줄바꿈 +
/// `공휴일은 입력할 수 없습니다.` 처럼.
///
/// 컬럼 이름이 뜻을 배신하는 자리다.
///
/// | 컬럼 | 실제 뜻 |
/// |---|---|
/// | `HYUIL_YN` | 공휴일인가 (1이면 막힘) |
/// | `HYUIL_MSG` | ⚠ 그때 띄울 **문구** |
/// | `DAYS` | ⚠ 7일 초과인가 (1이면 막힘). 날짜 수가 아니다 |
/// | `DATE_SEVEN` | ⚠ 그때 띄울 **문구** (`"7일 이내 날짜를 선택해주십시오"`) |
///
/// 막히지 않을 때는 두 문구 자리에 `"0"` 이 온다.
///
/// 주말은 공휴일이 아니다 — 일요일(2026-09-13)도 `HYUIL_YN=0` 이었다.
/// 막는 것은 **법정공휴일**뿐이다.
class SangdamDateCheck {
  const SangdamDateCheck(this.raw);
  final Map<String, dynamic> raw;

  bool get isHoliday => _s(raw['HYUIL_YN']) == '1';
  bool get overSevenDays => _s(raw['DAYS']) == '1';

  String get _holidayMsg => _msg(raw['HYUIL_MSG']);
  String get _sevenMsg => _msg(raw['DATE_SEVEN']);

  /// 막힌 사유. 통과면 null.
  ///
  /// 원본은 **공휴일을 먼저** 본다 — 둘 다 걸리는 날(예: 추석 연휴이면서
  /// 7일 초과)에는 공휴일 문구가 뜬다.
  String? get blockReason {
    if (isHoliday) {
      return _holidayMsg.isEmpty ? '공휴일은 입력할 수 없습니다.' : _holidayMsg;
    }
    if (overSevenDays) {
      return _sevenMsg.isEmpty ? '7일 이내 날짜를 선택해주십시오' : _sevenMsg;
    }
    return null;
  }

  /// 막히지 않을 때 `"0"` 이 들어오므로 문구로 쓰지 않는다.
  ///
  /// 줄바꿈은 서버가 이미 진짜 개행 문자로 넣어 준다 — 변환하지 않는다.
  static String _msg(Object? v) {
    final s = _s(v);
    return (s == '0' || s.isEmpty) ? '' : s;
  }
}

/// 내 상담 신청 1건.
///
/// 원본 그리드 헤더로 확인한 매핑:
///
/// | 화면 표기 | 컬럼 |
/// |---|---|
/// | 상담방법 | `SANGDAM_BANGBEOP_GB_NM` |
/// | 상담교수 | `NAME` |
/// | 희망일자 / 희망시간 | `SANGDAM_DT` / `SANGDAM_TIME` |
/// | 신청일자 | `SINCH_DT` |
/// | 진행상태 | `JINHAENG_ST_NM` |
///
/// TODO(상담 상세): 상담이 끝나면 교수가 적는 내용이 더 붙는 것으로 보이지만,
/// 이 계정은 상담 내역이 0행이라 **어떤 컬럼으로 오는지 확인하지 못했다.**
class SangdamRequest {
  const SangdamRequest(this.raw);
  final Map<String, dynamic> raw;

  String get insaNo => _s(raw['INSA_NO']);

  /// 화면 표기 "상담교수".
  String get gyosuNm => _s(raw['NAME']);

  /// 화면 표기 "상담방법". 컬럼에 `_GB_` 가 들어간다.
  String get bangbeopNm => _s(raw['SANGDAM_BANGBEOP_GB_NM']);

  String get sangdamDt => fmtDate(raw['SANGDAM_DT']);
  String get sangdamTime => _s(raw['SANGDAM_TIME']);

  /// 화면 표기 "신청일자" — 희망일자와 다르다.
  String get sinchDt => fmtDate(raw['SINCH_DT']);

  /// 화면 표기 "진행상태". **접수 혹은 완료면 취소할 수 없다**(원본 제한).
  String get jinhaengNm => _s(raw['JINHAENG_ST_NM']);

  String get contents => _s(raw['SANGDAM_SINCH_CONTENTS']);

  /// 체크된 상담 영역들.
  List<SangdamYeongyeok> get yeongyeok => [
    for (final y in SangdamYeongyeok.values)
      if (_s(raw[y.column]) == '1') y,
  ];
}

// ──────────────────── 동아리신설신청 (7010702) ────────────────────

/// 내 동아리 신설신청 1건.
///
/// 신청한 적이 없어도 **1행은 온다** — 컬럼이 전부 null 이고 `SEUNGIN_GB`
/// 만 `0` 이다. 행이 있다고 신청한 것으로 보면 안 된다.
class DongariSinseol {
  const DongariSinseol(this.raw);
  final Map<String, dynamic> raw;

  String get dongariCd => _s(raw['DONGARI_CD']);
  String get dongariNm => _s(raw['DONGARI_NM']);
  String get bunyaGb => _s(raw['HDONG_BUNYA_GB']);
  String get mokjeok => _s(raw['HDONG_MOKJEOK']);
  String get fileNm => _s(raw['SINCH_FILE_NM']);
  String get filePath => _s(raw['SINCH_FILE_PATH']);
  String get sinchDt => fmtDate(raw['SINCH_DT']);
  String get seunginDt => fmtDate(raw['SEUNGIN_DT']);
  String get banryeoSayu => _s(raw['BANRYEO_SAYU_GB']);
  String get bigo => _s(raw['BIGO']);

  /// 학적상태 `1` = 재학. 원본은 재학생만 신설신청을 받는다.
  bool get enrolled => _s(raw['HAKJEOK_ST']) == '1';

  /// 승인구분 (공통코드: `1` 신청 · `2` 승인 · `3` 반려 · `4` 폐지).
  /// 신청 전에는 `0` 이다.
  String get seunginGb => _s(raw['SEUNGIN_GB']);

  /// 실제로 신청했는가. 동아리명이 비어 있으면 빈 행이다.
  bool get applied => dongariNm.isNotEmpty;

  bool get approved => seunginGb == '2';
  bool get rejected => seunginGb == '3';

  /// 취소할 수 없는 사유. 통과면 null. 원본 `alert()` 문구 그대로.
  String? get cancelBlockReason {
    if (!applied) return '동아리 신설신청 내역이 없습니다.';
    if (approved) return '승인된 동아리는 신청 취소할 수 없습니다.';
    if (rejected) return '반려된 동아리는 신청 취소할 수 없습니다.';
    return null;
  }
}

// ──────────────────── 동아리가입신청 (7010703) ────────────────────

/// 가입할 수 있는 동아리 1건.
///
/// **이름이 뜻을 배신하는 자리다.** 원본 그리드 헤더로 확인한 매핑:
///
/// | 화면 표기 | 컬럼 |
/// |---|---|
/// | 동아리명 / 동아리구분 | `DONGARI_NM` / `DONGARI_GB` |
/// | ⚠ **동아리회장** | `NAME` (내 이름이 아니다) |
/// | ⚠ **신설일자** | `SINCH_DT` (내 신청일이 아니다) |
/// | 회원수 | `HUEWON_CNT` |
/// | 신청(버튼) | `SINCH_BTN` |
class Dongari {
  const Dongari(this.raw);
  final Map<String, dynamic> raw;

  String get dongariCd => _s(raw['DONGARI_CD']);
  String get dongariNm => _s(raw['DONGARI_NM']);

  /// `정규` 등. 코드가 아니라 이미 이름으로 온다.
  String get dongariGb => _s(raw['DONGARI_GB']);

  /// 화면 표기 "동아리회장" — 이 동아리 회장의 이름이다.
  String get hoejangNm => _s(raw['NAME']);

  /// 화면 표기 "신설일자" — 동아리가 만들어진 날이다.
  String get sinseolDt => fmtDate(raw['SINCH_DT']);

  int get huewonCnt => _i(raw['HUEWON_CNT']);

  /// 버튼에 적히는 말. 서버가 `"신청"` 처럼 문구를 그대로 준다.
  String get sinchBtn => _s(raw['SINCH_BTN']);

  /// 이미 신청했는가. `0` 이면 아직이다.
  bool get applied => _s(raw['SINCH_YN']) == '1';
}

/// 그 동아리의 가입 현황.
///
/// ⚠ **응답에 다른 학생의 학번이 그대로 들어 있다**(회원 명단 `HAKBEON`,
/// 거절 내역 `HAKBEON`). 원본 화면은 그걸 표로 뿌리지만, 앱은 남의 학번을
/// 노출하지 않고 **직책별 인원수와 거절 건수로만 요약한다.**
class DongariHyeonhwang {
  const DongariHyeonhwang({
    required this.members,
    required this.rejected,
  });

  /// 회원 원본 행들. 화면에는 요약만 쓴다.
  final List<Map<String, dynamic>> members;

  /// 가입 거절 원본 행들.
  final List<Map<String, dynamic>> rejected;

  int get memberCount => members.length;
  int get rejectedCount => rejected.length;

  /// 직책별 인원수. 화면 표기는 "동아리직책"(`JIKCHAEK_GB`)이고
  /// `회장` · `부회장` · `회원` 처럼 이름으로 온다.
  Map<String, int> get byJikchaek {
    final m = <String, int>{};
    for (final r in members) {
      final k = _s(r['JIKCHAEK_GB']);
      if (k.isEmpty) continue;
      m[k] = (m[k] ?? 0) + 1;
    }
    return m;
  }

  /// 거절 사유별 건수. 화면 표기는 "반려사유"(`GEOJEOL_SAYU_GB`)이고
  /// `동아리회칙 기준미달` 처럼 이름으로 온다.
  Map<String, int> get byGeojeolSayu {
    final m = <String, int>{};
    for (final r in rejected) {
      final k = _s(r['GEOJEOL_SAYU_GB']);
      if (k.isEmpty) continue;
      m[k] = (m[k] ?? 0) + 1;
    }
    return m;
  }
}

// ──────────── 카드학생증신청 및 개인정보 동의 (7010707) ────────────

/// 카드학생증 신청 이력 **1건**.
///
/// **여러 행이 온다.** 원본이 `DG_GRID01` 그리드로 받는 자리라 지난 발급과
/// 새 신청이 함께 쌓인다. 실제로 확인한 모습:
///
/// ```
/// SEUNGIN_GB=20 "승인"  20250922000000   ← 예전에 발급받은 것
/// SEUNGIN_GB=10 "신청"  20260912000000   ← 새로 낸 신청
/// ```
///
/// 첫 행만 보면 "승인 완료라 취소 불가"로 잘못 판단하게 된다 —
/// 정작 취소할 수 있는 것은 뒤에 있는 "신청" 행이다.
///
/// 원본 그리드 헤더: 대학 · 학과 · 학년 · 학번 · 성명 · 신청일자 · **진행상태**.
class CardSincheong {
  const CardSincheong(this.raw);
  final Map<String, dynamic> raw;

  String get daehakNm => _s(raw['NOW_DAEHAK_NM']);
  String get hakgwaNm => _s(raw['NOW_HAKGWA_NM']);
  String get haknyeon => _s(raw['HAKNYEON']);
  String get hakbeon => _s(raw['HAKBEON']);
  String get name => _s(raw['NAME']);

  /// `20250922000000` 처럼 시각까지 붙어 온다.
  String get sinchDt => fmtDate(raw['SINCH_DT']);

  /// 화면 표기 "진행상태".
  String get jinhaengNm => _s(raw['SEUNGIN_GB_NM']);

  /// `10` 신청 · `20` 승인 (실응답으로 확인).
  String get seunginGb => _s(raw['SEUNGIN_GB']);

  String get hakjeokStNm => _s(raw['HAKJEOK_ST_NM']);

  /// 학적상태 `1` = 재학. 원본은 재학생만 신청을 받는다.
  bool get enrolled => _s(raw['HAKJEOK_ST']) == '1';

  /// 아직 처리되지 않은 신청인가.
  ///
  /// 원본은 **이름**(`SEUNGIN_GB_NM == "신청"`)으로 판정하므로 그대로 따르고,
  /// 확인된 코드(`10`)를 보조로 함께 본다.
  bool get pending => jinhaengNm == '신청' || seunginGb == '10';

  bool get approved => jinhaengNm == '승인' || seunginGb == '20';
}

