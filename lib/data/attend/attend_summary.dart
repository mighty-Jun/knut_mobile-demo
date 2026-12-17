import 'attend_models.dart';

enum AttendLevel { ok, warn, over }

/// 출결 상태 분류.
enum AttendStatus { present, late, absent, excused, pending }

AttendStatus attendStatusOf(String chulgyeolNm) {
  switch (chulgyeolNm) {
    case '출석':
      return AttendStatus.present;
    case '지각':
      return AttendStatus.late;
    case '결석':
      return AttendStatus.absent;
    case '공결':
    case '병결':
    case '인정결석':
    case '출석인정':
      return AttendStatus.excused;
    default:
      return AttendStatus.pending; // 미입력 등
  }
}

/// 강의 회차 1건의 출결 표시.
class SessionMark {
  const SessionMark({required this.date, required this.raw});

  /// "20260902"
  final String date;

  /// 원본 CHULGYEOL_NM ("출석"/"지각"/"결석"/"공결"/"미입력"…)
  final String raw;

  AttendStatus get status => attendStatusOf(raw);

  DateTime? get d {
    if (date.length != 8) return null;
    final y = int.tryParse(date.substring(0, 4));
    final m = int.tryParse(date.substring(4, 6));
    final day = int.tryParse(date.substring(6, 8));
    if (y == null || m == null || day == null) return null;
    return DateTime(y, m, day);
  }

  bool get isPast {
    final dt = d;
    return dt != null && !dt.isAfter(DateTime.now());
  }

  Map<String, dynamic> toJson() => {'d': date, 's': raw};
  factory SessionMark.fromJson(Map<String, dynamic> j) =>
      SessionMark(date: '${j['d'] ?? ''}', raw: '${j['s'] ?? ''}');
}

/// 한 강좌의 전체 출결 현황 (회차별).
class CourseAttendance {
  const CourseAttendance({required this.courseKey, required this.marks});

  /// `CORS_GB|BUNBAN|GWAMOK_CD` — Course.attendKey 와 동일.
  final String courseKey;

  /// 회차별 출결 (시간순).
  final List<SessionMark> marks;

  int get planned => marks.length;
  int get held => marks.where((m) => m.isPast).length;

  int _count(AttendStatus s) => marks.where((m) => m.status == s).length;
  int get present => _count(AttendStatus.present);
  int get late => _count(AttendStatus.late);
  int get absent => _count(AttendStatus.absent);
  int get excused => _count(AttendStatus.excused);
  int get pending => _count(AttendStatus.pending);

  /// 지각 3회 = 결석 1회 환산.
  int get absenceEquiv => absent + late ~/ 3;

  /// 학칙: 총 수업시수의 1/4 초과 결석 시 F. 한도 = ceil(planned/4).
  int get limit => planned <= 0 ? 0 : (planned / 4).ceil();

  double get ratio => limit == 0 ? 0 : absenceEquiv / limit;

  AttendLevel get level {
    if (limit > 0 && absenceEquiv > limit) return AttendLevel.over;
    if (limit > 0 && ratio >= 0.7) return AttendLevel.warn;
    return AttendLevel.ok;
  }

  bool get hasIssue => level != AttendLevel.ok;

  Map<String, dynamic> toJson() => {
    'k': courseKey,
    'm': [for (final m in marks) m.toJson()],
  };

  factory CourseAttendance.fromJson(Map<String, dynamic> j) => CourseAttendance(
    courseKey: '${j['k']}',
    marks: [
      for (final e in (j['m'] as List? ?? const []))
        SessionMark.fromJson((e as Map).cast<String, dynamic>()),
    ],
  );

  /// `hl0301_jucha_ajax` 회차 목록에서.
  factory CourseAttendance.fromSessions(List<AttendSession> sessions) {
    final key = sessions.isEmpty
        ? ''
        : '${sessions.first.corsGb}|${sessions.first.bunban}|'
              '${sessions.first.gwamokCd}';
    return CourseAttendance(
      courseKey: key,
      marks: [
        for (final s in sessions)
          SessionMark(date: s.ganguiDt, raw: s.chulgyeolNm),
      ],
    );
  }
}
