import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/attend/attend_models.dart';
import 'package:knut_mobile/data/attend/attend_summary.dart';

String _ymd(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

/// planned 회차: 앞에서부터 absent/late/excused, 나머지는 과거=출석 / 미래=미입력.
List<SessionMark> _marks({
  int absent = 0,
  int late = 0,
  int excused = 0,
  int planned = 16,
}) {
  final now = DateTime.now();
  return [
    for (var i = 0; i < planned; i++)
      SessionMark(
        date: _ymd(now.subtract(Duration(days: (8 - i) * 7))),
        raw: i < absent
            ? '결석'
            : i < absent + late
            ? '지각'
            : i < absent + late + excused
            ? '공결'
            : now.subtract(Duration(days: (8 - i) * 7)).isAfter(now)
            ? ''
            : '출석',
      ),
  ];
}

void main() {
  group('CourseAttendance', () {
    test('지각 3회 = 결석 1회 환산', () {
      final a = CourseAttendance(
        courseKey: 'k',
        marks: _marks(absent: 1, late: 3),
      );
      expect(a.absenceEquiv, 2);
      expect(a.limit, 4); // ceil(16/4)
    });

    test('한도 초과 → over', () {
      final a = CourseAttendance(courseKey: 'k', marks: _marks(absent: 5));
      expect(a.level, AttendLevel.over);
      expect(a.hasIssue, isTrue);
    });

    test('70% 도달 → warn', () {
      final a = CourseAttendance(courseKey: 'k', marks: _marks(absent: 3));
      expect(a.ratio, 0.75);
      expect(a.level, AttendLevel.warn);
    });

    test('양호 → ok', () {
      final a = CourseAttendance(
        courseKey: 'k',
        marks: _marks(absent: 1, late: 1),
      );
      expect(a.level, AttendLevel.ok);
      expect(a.hasIssue, isFalse);
    });

    test('fromSessions: 회차별 raw 보존 + 집계', () {
      final now = DateTime.now();
      AttendSession s(String dt, String c) => AttendSession.fromJson({
        'GANGUI_JUCHA': '01',
        'GANGUI_DT': dt,
        'STT_TIME': '0900',
        'END_TIME': '1015',
        'CORS_GB': '1',
        'BUNBAN': '1',
        'GWAMOK_CD': 'D00103',
        'CHULGYEOL_NM': c,
      });
      final a = CourseAttendance.fromSessions([
        s(_ymd(now.subtract(const Duration(days: 21))), '결석'),
        s(_ymd(now.subtract(const Duration(days: 14))), '지각'),
        s(_ymd(now.subtract(const Duration(days: 7))), '공결'),
        s(_ymd(now.subtract(const Duration(days: 1))), '출석'),
        s(_ymd(now.add(const Duration(days: 7))), '미입력'),
      ]);
      expect(a.courseKey, '1|1|D00103');
      expect(a.planned, 5);
      expect(a.held, 4);
      expect(a.absent, 1);
      expect(a.late, 1);
      expect(a.excused, 1);
      expect(a.pending, 1);
      expect(a.marks[0].raw, '결석');
    });

    test('toJson/fromJson 왕복', () {
      final a = CourseAttendance(
        courseKey: '1|1|x',
        marks: _marks(absent: 2, late: 1),
      );
      final r = CourseAttendance.fromJson(a.toJson());
      expect(r.courseKey, a.courseKey);
      expect(r.marks.length, a.marks.length);
      expect(r.absent, a.absent);
    });
  });
}
