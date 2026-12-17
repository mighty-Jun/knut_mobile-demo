String _s(Object? v) => v == null ? '' : '$v';
int _i(Object? v) => v == null ? 0 : int.tryParse('$v') ?? 0;

/// `20260911` → `2026.09.11`
String formatYmd(String ymd) => ymd.length == 8
    ? '${ymd.substring(0, 4)}.${ymd.substring(4, 6)}.${ymd.substring(6)}'
    : ymd;

/// 생활관 상벌점.
class SangbeolRecord {
  const SangbeolRecord({
    required this.year,
    required this.hakgi,
    required this.isSang,
    required this.name,
    required this.point,
    required this.date,
    required this.reason,
    required this.note,
    required this.dormNm,
    required this.hosilNm,
  });

  final String year;
  final String hakgi;

  /// SANGBEOL_GB 1=상점, 2=벌점.
  final bool isSang;

  /// "상점" / "벌점".
  final String name;
  final int point;
  final String date;
  final String reason;
  final String note;
  final String dormNm;
  final String hosilNm;

  factory SangbeolRecord.fromRow(Map<String, dynamic> r) => SangbeolRecord(
    year: _s(r['YEAR']),
    hakgi: _s(r['HAKGI']),
    isSang: _s(r['SANGBEOL_GB']) == '1',
    name: _s(r['SANGBEOL_NM']),
    point: _i(r['SANGBEOL_PNT']),
    date: _s(r['SANGBEOL_DT']),
    reason: _s(r['SANGBEOL_SAYU_NM']),
    note: _s(r['BIGO']),
    dormNm: _s(r['DORM_NM']),
    hosilNm: _s(r['HOSIL_NM']),
  );
}

/// 내 생활관 배정 정보. 고장신고·외박신청이 공통으로 쓴다.
class DormAssignment {
  const DormAssignment({
    required this.campusGb,
    required this.dormGb,
    required this.hosilCd,
    required this.dormNm,
    required this.hosilNm,
    required this.campusNm,
    required this.isResident,
    required this.inPeriod,
    required this.ipjuSttDt,
    required this.ipjuEndDt,
    required this.notice,
  });

  final String campusGb;
  final String dormGb;

  /// BAEJEONG_HOSIL_CD — 신고/신청 시 그대로 넘긴다.
  final String hosilCd;
  final String dormNm;
  final String hosilNm;
  final String campusNm;

  /// GWANSAENG_YN — 관생(입주자) 여부.
  final bool isResident;

  /// GIGAN_CHK — 입주기간 안인지.
  final bool inPeriod;
  final String ipjuSttDt;
  final String ipjuEndDt;

  /// 화면에 띄우는 안내문(DONGUISEO_CONTENTS).
  final String notice;

  factory DormAssignment.fromRow(Map<String, dynamic> r) => DormAssignment(
    campusGb: _s(r['CAMPUS_GB']),
    dormGb: _s(r['DORM_GB']),
    hosilCd: _s(r['BAEJEONG_HOSIL_CD']),
    dormNm: _s(r['DORM_NM']),
    hosilNm: _s(r['HOSIL_NM']),
    campusNm: _s(r['CAMPUS_NM']),
    // 고장신고 응답은 GWANSAENG_YN, 외박 응답은 입주기간 필드로 판단한다.
    isResident: _s(r['GWANSAENG_YN']) == '1' || _s(r['HOSIL_NM']).isNotEmpty,
    inPeriod: _s(r['GIGAN_CHK']) == '1',
    ipjuSttDt: _s(r['IPJU_STT_DT']),
    ipjuEndDt: _s(r['IPJU_END_DT']),
    notice: _s(r['DONGUISEO_CONTENTS']),
  );
}

/// 고장신고 내역.
class GojangRecord {
  const GojangRecord({
    required this.date,
    required this.dormNm,
    required this.hosilNm,
    required this.content,
    required this.status,
  });

  final String date;
  final String dormNm;
  final String hosilNm;
  final String content;

  /// JINHAENG_ST — 진행상태.
  final String status;

  factory GojangRecord.fromRow(Map<String, dynamic> r) => GojangRecord(
    date: _s(r['SINCH_DT']),
    dormNm: _s(r['DORM_NM']),
    hosilNm: _s(r['HOSIL_NM']),
    content: _s(r['GOJANG_NAEYEOK']),
    status: _s(r['JINHAENG_ST']),
  );
}

/// 외박 신청내역.
class OebakRecord {
  const OebakRecord({
    required this.raw,
    required this.sinchDt,
    required this.sttDt,
    required this.endDt,
    required this.gigan,
    required this.dayCount,
    required this.oebakGb,
    required this.oebakNm,
    required this.destination,
    required this.reason,
    required this.approvalGb,
    required this.approvalNm,
    required this.approvalDt,
  });

  /// 취소(deleteList) 는 서버가 준 행을 그대로 되돌려줘야 하므로 원본을 들고 있는다.
  final Map<String, dynamic> raw;
  final String sinchDt;
  final String sttDt;
  final String endDt;
  final String gigan;
  final String dayCount;
  final String oebakGb;
  final String oebakNm;
  final String destination;
  final String reason;
  final String approvalGb;
  final String approvalNm;
  final String approvalDt;

  /// SEUNGIN_GB 1 = 신청(대기). 이 상태에서만 취소할 수 있다.
  bool get canCancel => approvalGb == '1';

  factory OebakRecord.fromRow(Map<String, dynamic> r) => OebakRecord(
    raw: r,
    sinchDt: _s(r['SINCH_DT']),
    sttDt: _s(r['STT_DT']),
    endDt: _s(r['END_DT']),
    gigan: _s(r['OEBAK_GIGAN']),
    dayCount: _s(r['OEBAK_DD_CNT']),
    oebakGb: _s(r['OEBAK_GB']),
    oebakNm: _s(r['OEBAK_NM']),
    destination: _s(r['HAENGSEONJI']),
    reason: _s(r['OEBAK_SAYU']),
    approvalGb: _s(r['SEUNGIN_GB']),
    approvalNm: _s(r['SEUNGIN_NM']),
    approvalDt: _s(r['SEUNGIN_DT']),
  );
}
