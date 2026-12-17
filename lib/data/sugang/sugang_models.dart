/// 수강 섹션 모델 (`haksa/sueop`, `haksa/haksaeng`).
library;

String _s(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => v == null ? 0 : (num.tryParse('$v')?.round() ?? 0);

String fmtDate(Object? v) {
  final s = _s(v);
  if (s.length != 8) return s;
  return '${s.substring(0, 4)}-${s.substring(4, 6)}-${s.substring(6)}';
}

/// 학교가 위지윅으로 저장한 안내문에서 텍스트만.
String stripHtml(String html) => html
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
    .replaceAll(RegExp(r'[ \t]+\n'), '\n')
    .replaceAll(RegExp(r'\n{3,}'), '\n\n')
    .trim();

// ───────────────────────── 수강상담내역조회 (7010210) ─────────────────────────

/// 수강상담 학생 정보와 상담 내용.
class SangdamRecord {
  const SangdamRecord({
    required this.name,
    required this.hakgwa,
    required this.haknyeon,
    required this.hakjeokSt,
    required this.sugangYn,
    required this.date,
    required this.contents,
  });

  final String name;
  final String hakgwa;
  final String haknyeon;
  final String hakjeokSt;

  /// 수강신청 완료 표시. 서버가 `○` / `×` 같은 글자로 준다.
  final String sugangYn;

  final String date;
  final String contents;

  factory SangdamRecord.from(
    Map<String, dynamic> stu,
    Map<String, dynamic>? memo,
  ) => SangdamRecord(
    name: _s(stu['NAME']),
    hakgwa: _s(stu['NOW_HAKGWA_NM']),
    haknyeon: _s(stu['HAKNYEON']),
    hakjeokSt: _s(stu['HAKJEOK_ST_NM']),
    sugangYn: _s(stu['SUGANG_YN']),
    date: fmtDate(memo?['SANGDAM_DT'] ?? stu['SANGDAM_DT']),
    contents: _s(memo?['SANGDAM_CONTENTS']),
  );
}

// ───────────────────────── 수강가능학점조회 (7010215) ─────────────────────────

/// ///
/// 학점 항목들이 `"19 / 20"`(신청/한도) 형태의 **문자열**로 온다. 서버가 이미
/// 조합해 주므로 앱에서 다시 계산하지 않는다.
class SugangLimit {
  const SugangLimit(this.raw);
  final Map<String, dynamic> raw;

  String get name => _s(raw['NAME']);
  String get year => _s(raw['YEAR']);
  String get hakgi => _s(raw['HAKGI']);

  /// 이번 학기 신청/한도.
  String get hakgiText => _s(raw['SUGANG_ENBL_HAKJEOM_TXT']);
  int get sugangHakjeom => _i(raw['SUGANG_HAKJEOM']);

  /// 연간 이수/한도.
  String get yearText => _s(raw['YEAR_ENV_HAKJEOM_TXT']);
  int get yearIsuHakjeom => _i(raw['YEAR_ISU_HAKJEOM']);

  int get joleopHakjeom => _i(raw['JOLUP_HAKJEOM']);
  int get iwolHakjeom => _i(raw['IWOL_HAKJEOM']);
  int get jikjeonHakjeom => _i(raw['JIKJEON_SUGANG_HAKJEOM']);
  bool get warned => _s(raw['HAKSA_GYEONGGO_YN']) == '1';

  /// 원격/온라인 과목 상한. 역시 `"3 / 12"` 문자열.
  String get ocuTotal => _s(raw['TOT_OCU_HAKJEOM']);
  String get ocuHakgi => _s(raw['HAKGI_OCU_HAKJEOM']);
  String get kmoocTotal => _s(raw['TOT_KMOOC_HAKJEOM']);
  String get kmoocHakgi => _s(raw['HAKGI_KMOOC_HAKJEOM']);
}

// ───────────────────────────── 휴보강조회 (7010218) ─────────────────────────────

/// 휴강 한 건과 그에 대응하는 보강.
///
/// 요일·주차는 서버가 `YOIL_NM`("수요일") · `JUCHA_NM`("2주차") 으로 이름까지
/// 만들어 준다. 코드(`YOIL_GB`)를 앱에서 다시 풀 필요가 없다.
/// 휴강일은 `HYUGANG_DT` 가 아니라 **`GANGUI_DT`**(원래 강의일)다.
class HyubogangRecord {
  const HyubogangRecord(this.raw);
  final Map<String, dynamic> raw;

  String get gwamokNm => _s(raw['GWAMOK_NM']);
  String get gwamokCd => _s(raw['GWAMOK_CD']);
  String get gyosuNm => _s(raw['GYOSU_NM']);
  String get hakgwaNm => _s(raw['HAKGWA_NM']);
  int get bunban => _i(raw['BUNBAN']);

  /// 휴강(원래 강의일).
  String get hyugangDate => fmtDate(raw['GANGUI_DT']);
  String get hyugangYoil => _s(raw['YOIL_NM']);
  String get hyugangGyosi => _s(raw['GYOSI']);
  String get hyugangJucha => _s(raw['GANGUI_JUCHA_NM']);

  /// 보강.
  String get bogangDate => fmtDate(raw['BOGANG_DT']);
  String get bogangYoil => _s(raw['BOGANG_YOIL_NM']);
  String get bogangGyosi => _s(raw['BOGANG_GYOSI']);
  String get bogangJucha => _s(raw['BOGANG_JUCHA_NM']);
  String get bogangGyosu => _s(raw['BOGANG_GYOSU_NM']);
  String get hosil => _s(raw['HOSIL_NM_NO']);

  bool get hasBogang => bogangDate.isNotEmpty;
}

// ───────────────────────── 수강철회신청 (7010211) ─────────────────────────

/// 철회 대상이 되는 수강 과목.
class CheolhoeCourse {
  const CheolhoeCourse(this.raw);
  final Map<String, dynamic> raw;

  String get gwamokCd => _s(raw['GWAMOK_CD']);
  String get gwamokNm => _s(raw['GWAMOK_NM']);
  String get isuNm => _s(raw['ISU_NM']);
  String get gyosuNm => _s(raw['GYOSU_NM']);
  String get hakgwaNm => _s(raw['HAKGWA_NM']);
  int get hakjeom => _i(raw['HAKJEOM']);
  int get bunban => _i(raw['BUNBAN']);
  String get year => _s(raw['YEAR']);
  String get hakgi => _s(raw['HAKGI']);

  /// 지금까지 철회한 과목 수. 3 이상이면 더 못 한다.
  int get cheolhoeCnt => _i(raw['CHEOLHOE_CNT']);

  /// 철회 신청 기간인지. 서버가 행마다 실어 준다.
  bool get periodOpen => _s(raw['EOPMUILJEONG_YN']) == 'Y';
}

/// 이미 낸 철회 신청 .
class CheolhoeRequest {
  const CheolhoeRequest(this.raw);
  final Map<String, dynamic> raw;

  String get gwamokCd => _s(raw['GWAMOK_CD']);
  String get gwamokNm => _s(raw['GWAMOK_NM']);
  String get isuNm => _s(raw['ISU_NM']);
  String get gyosuNm => _s(raw['GYOSU_NM']);
  String get hakgwaNm => _s(raw['HAKGWA_NM']);
  int get hakjeom => _i(raw['HAKJEOM']);
  int get bunban => _i(raw['BUNBAN']);
  String get sinchDate => fmtDate(raw['SINCH_DT']);
  String get seunginGb => _s(raw['SEUNGIN_GB']);

  /// `SEUNGIN_GB_NM` 이 아니다 — 그리드가 묶는 컬럼은 `SEUNGIN_NM`.
  String get seunginNm => _s(raw['SEUNGIN_NM']);

  /// 승인된 건은 취소할 수 없다.
  bool get approved => seunginGb == '2';
}
