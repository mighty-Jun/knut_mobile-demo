String _s(Object? v) => v?.toString().trim() ?? '';

/// 전자출결 - 내가 수강 중인 강좌 (`hl0301_gangjwa_ajax`).
class AttendCourse {
  const AttendCourse({
    required this.gwamokCd,
    required this.gwamokNm,
    required this.professor,
    required this.label,
    required this.corsGb,
    required this.bunban,
    required this.year,
    required this.hakgi,
  });

  final String gwamokCd;
  final String gwamokNm;
  final String professor;
  final String label;
  final String corsGb;
  final int bunban;
  final String year;
  final String hakgi;

  factory AttendCourse.fromJson(Map<String, dynamic> r) => AttendCourse(
    gwamokCd: _s(r['GWAMOK_CD']),
    gwamokNm: _s(r['GWAMOK_NM']),
    professor: _s(r['HEADER_NM']),
    label: _s(r['LABEL']),
    corsGb: _s(r['CORS_GB']),
    bunban: int.tryParse(_s(r['BUNBAN'])) ?? 1,
    year: _s(r['YEAR']),
    hakgi: _s(r['HAKGI']),
  );
}

/// 강좌의 주차별 강의세션 (`hl0301_jucha_ajax`).
class AttendSession {
  const AttendSession({
    required this.raw,
    required this.ganguiJucha,
    required this.juchaLabel,
    required this.ganguiDt,
    required this.dGanguiDt,
    required this.yoilGb,
    required this.gyosi,
    required this.sttTime,
    required this.endTime,
    required this.hosilCd,
    required this.siganpyoNm,
    required this.chulgyeolNm,
    required this.inputYn,
    required this.gwamokCd,
    required this.gwamokNm,
    required this.professor,
    required this.corsGb,
    required this.bunban,
    required this.year,
    required this.hakgi,
  });

  /// hl0302 페이지 제출 시 넘겨야 하는 원본 필드 전체.
  final Map<String, dynamic> raw;

  final String ganguiJucha; // "01"
  final String juchaLabel; // D_GANGUI_JUCHA
  final String ganguiDt; // "20260902"
  final String dGanguiDt; // "2026.09.02(수) 13:00"
  final String yoilGb; // "4"
  final String gyosi; // "C03"
  final String sttTime; // "1300"
  final String endTime; // "1415"
  final String hosilCd; // "W18113"
  final String siganpyoNm; // "5A,5B,6A"
  final String chulgyeolNm; // "출석" / "미입력" ...
  final String inputYn; // "1" = 입력 가능
  final String gwamokCd;
  final String gwamokNm;
  final String professor;
  final String corsGb;
  final int bunban;
  final String year;
  final String hakgi;

  bool get inputable => inputYn == '1';

  /// 선택 식별용 (같은 날 여러 회차 구분).
  String get id => '$ganguiJucha|$ganguiDt|$gyosi|$sttTime';

  /// 이미 출결이 기록됨 (미입력/결석이 아님).
  bool get recorded {
    final n = chulgyeolNm;
    return n.isNotEmpty && n != '미입력' && n != '결석';
  }

  DateTime? get date {
    if (ganguiDt.length != 8) return null;
    final y = int.tryParse(ganguiDt.substring(0, 4));
    final m = int.tryParse(ganguiDt.substring(4, 6));
    final d = int.tryParse(ganguiDt.substring(6, 8));
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  int _hm(String t) => t.length == 4
      ? int.parse(t.substring(0, 2)) * 60 + int.parse(t.substring(2))
      : 0;

  DateTime? get startAt {
    final d = date;
    if (d == null) return null;
    final m = _hm(sttTime);
    return d.add(Duration(minutes: m));
  }

  DateTime? get endAt {
    final d = date;
    if (d == null) return null;
    final m = _hm(endTime);
    return d.add(Duration(minutes: m == 0 ? _hm(sttTime) + 75 : m));
  }

  bool get isToday {
    final dt = date;
    if (dt == null) return false;
    final now = DateTime.now();
    return dt.year == now.year && dt.month == now.month && dt.day == now.day;
  }

  bool get isNow {
    final s = startAt, e = endAt;
    if (s == null || e == null) return false;
    final now = DateTime.now();
    return !now.isBefore(s) && !now.isAfter(e.add(const Duration(minutes: 10)));
  }

  /// 지금에서 얼마나 먼가 (정렬용 점수, 작을수록 가까움).
  /// 진행 중=0, 미래는 분 단위, 과거는 분 + 소폭 페널티.
  int _nearScore(DateTime now) {
    if (isNow) return 0;
    final s = startAt;
    if (s == null) return 1 << 29;
    final diff = s.difference(now).inMinutes;
    return diff >= 0 ? diff : -diff + 5;
  }

  /// 목록에서 지금 시각에 가장 가까운 세션.
  static AttendSession? nearest(List<AttendSession> list) {
    if (list.isEmpty) return null;
    final now = DateTime.now();
    return list.reduce(
      (a, b) => a._nearScore(now) <= b._nearScore(now) ? a : b,
    );
  }

  String get timeRange {
    String hhmm(String t) =>
        t.length == 4 ? '${t.substring(0, 2)}:${t.substring(2)}' : t;
    return '${hhmm(sttTime)} ~ ${hhmm(endTime)}';
  }

  factory AttendSession.fromJson(Map<String, dynamic> r) => AttendSession(
    raw: r,
    ganguiJucha: _s(r['GANGUI_JUCHA']),
    juchaLabel: _s(r['D_GANGUI_JUCHA']),
    ganguiDt: _s(r['GANGUI_DT']),
    dGanguiDt: _s(r['D_GANGUI_DT']),
    yoilGb: _s(r['YOIL_GB']),
    gyosi: _s(r['GYOSI']),
    sttTime: _s(r['STT_TIME']),
    endTime: _s(r['END_TIME']),
    hosilCd: _s(r['D_HOSIL_CD']),
    siganpyoNm: _s(r['SIGANPYO_NM']),
    chulgyeolNm: _s(r['CHULGYEOL_NM']),
    inputYn: _s(r['INPUT_YN']),
    gwamokCd: _s(r['GWAMOK_CD']),
    gwamokNm: _s(r['GWAMOK_NM']),
    professor: _s(r['GYOSU_NM']),
    corsGb: _s(r['CORS_GB']),
    bunban: int.tryParse(_s(r['BUNBAN'])) ?? 1,
    year: _s(r['YEAR']),
    hakgi: _s(r['HAKGI']),
  );
}

/// `hl0302_haksaeng_ajax` 결과.
class AttendResult {
  const AttendResult({
    required this.ok,
    required this.name,
    required this.message,
  });
  final bool ok;
  final String name;
  final String message;
}
