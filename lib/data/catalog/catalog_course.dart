/// 강좌개설현황 한 건.
class CatalogCourse {
  const CatalogCourse({
    required this.year,
    required this.hakgi,
    required this.corsGb,
    required this.gwamokCd,
    required this.gwamokNm,
    required this.bunban,
    required this.campusNm,
    required this.hakgwaNm,
    required this.isuNm,
    required this.hakjeom,
    required this.haknyeon,
    required this.gyosuNm,
    required this.timeNm,
    required this.roomNm,
    required this.jehanInwon,
    required this.sinchInwon,
    required this.pyegangYn,
    required this.ganguiNm,
  });

  final String year;
  final String hakgi;
  final String corsGb;
  final String gwamokCd;
  final String gwamokNm;
  final String bunban;
  final String campusNm;
  final String hakgwaNm;
  final String isuNm;
  final String hakjeom;
  final String haknyeon;
  final String gyosuNm;
  final String timeNm;
  final String roomNm;
  final int jehanInwon;
  final int sinchInwon;

  /// "개설" / "폐강" 등.
  final String pyegangYn;
  final String ganguiNm;

  bool get isClosed => pyegangYn.contains('폐강');

  /// 정원 대비 신청 비율 (정원 0이면 null).
  double? get fillRatio => jehanInwon > 0 ? sinchInwon / jehanInwon : null;

  static String _s(Object? v) => v == null ? '' : '$v';
  static int _i(Object? v) => v == null ? 0 : int.tryParse('$v') ?? 0;

  factory CatalogCourse.fromRow(Map<String, dynamic> r) => CatalogCourse(
    year: _s(r['YEAR']),
    hakgi: _s(r['HAKGI']),
    corsGb: _s(r['CORS_GB']),
    gwamokCd: _s(r['GWAMOK_CD']),
    gwamokNm: _s(r['GWAMOK_NM']),
    bunban: _s(r['BUNBAN']),
    campusNm: _s(r['CAMPUS_NM']),
    hakgwaNm: _s(r['HAKGWA_NM']),
    isuNm: _s(r['ISU_NM']),
    hakjeom: _s(r['HAKJEOM']),
    haknyeon: _s(r['HAKNYEON']),
    gyosuNm: _s(r['GYOSU_NM']),
    timeNm: _s(r['GANGUI_TIME_NM']),
    roomNm: _s(r['GANGUISIL_NM']),
    jehanInwon: _i(r['TOT_JEHAN_INWON']),
    sinchInwon: _i(r['TOT_SINCH_INWON']),
    pyegangYn: _s(r['PYEGANG_YN']),
    ganguiNm: _s(r['GANGUI_NM']),
  );

  Map<String, dynamic> toJson() => {
    'year': year,
    'hakgi': hakgi,
    'corsGb': corsGb,
    'gwamokCd': gwamokCd,
    'gwamokNm': gwamokNm,
    'bunban': bunban,
    'campusNm': campusNm,
    'hakgwaNm': hakgwaNm,
    'isuNm': isuNm,
    'hakjeom': hakjeom,
    'haknyeon': haknyeon,
    'gyosuNm': gyosuNm,
    'timeNm': timeNm,
    'roomNm': roomNm,
    'jehanInwon': jehanInwon,
    'sinchInwon': sinchInwon,
    'pyegangYn': pyegangYn,
    'ganguiNm': ganguiNm,
  };

  factory CatalogCourse.fromJson(Map<String, dynamic> j) => CatalogCourse(
    year: j['year'] as String,
    hakgi: j['hakgi'] as String,
    corsGb: j['corsGb'] as String,
    gwamokCd: j['gwamokCd'] as String,
    gwamokNm: j['gwamokNm'] as String,
    bunban: j['bunban'] as String,
    campusNm: j['campusNm'] as String,
    hakgwaNm: j['hakgwaNm'] as String,
    isuNm: j['isuNm'] as String,
    hakjeom: j['hakjeom'] as String,
    haknyeon: j['haknyeon'] as String,
    gyosuNm: j['gyosuNm'] as String,
    timeNm: j['timeNm'] as String,
    roomNm: j['roomNm'] as String,
    jehanInwon: j['jehanInwon'] as int,
    sinchInwon: j['sinchInwon'] as int,
    pyegangYn: j['pyegangYn'] as String,
    ganguiNm: j['ganguiNm'] as String,
  );
}

/// 콤보 항목 (`CODE` + `CD_NM`).
class CodeItem {
  const CodeItem(this.code, this.name);
  final String code;
  final String name;

  factory CodeItem.fromRow(Map<String, dynamic> r) =>
      CodeItem('${r['CODE'] ?? ''}', '${r['CD_NM'] ?? r['DATA'] ?? ''}');
}
