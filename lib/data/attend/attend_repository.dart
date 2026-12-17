import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/demo/demo_courses.dart';
import '../../core/demo/demo_errors.dart';
import '../semester/semester.dart';
import '../timetable/course.dart';
import 'attend_models.dart';

class AttendException implements Exception {
  AttendException(this.message);
  final String message;
  @override
  String toString() => 'AttendException: $message';
}

/// 전자출결.
///
/// 원래 앱은 학교 전자출결 시스템에 접속했다. 데모판은 수강 과목([demoCourses])
/// 으로 16주치 출결 회차를 만들어 돌려준다. 지난 회차는 대부분 출석이고 몇 번은
/// 지각·결석이다. 인증번호 제출은 아무 숫자 4자리면 이 기기 안에서만 "출석"으로
/// 바뀐다(앱을 다시 켜면 원래대로).
class AttendClient {
  AttendClient();

  /// 이번 실행 동안 제출해서 출석으로 바뀐 회차.
  static final _submitted = <String>{};

  Future<List<AttendCourse>> myCourses(String year, String hakgi) {
    final sem = _sem(year, hakgi);
    return demoDelay([
      for (final c in demoCourses(sem))
        AttendCourse(
          gwamokCd: c.gwamokCd,
          gwamokNm: c.gwamokNm,
          professor: c.professor,
          label: '${c.gwamokNm} (${c.professor})',
          corsGb: c.corsGb,
          bunban: int.tryParse(c.bunban) ?? 1,
          year: year,
          hakgi: hakgi,
        ),
    ]);
  }

  Future<List<AttendSession>> sessions(AttendCourse c) => sessionsFor(
    year: c.year,
    hakgi: c.hakgi,
    corsGb: c.corsGb,
    gwamokCd: c.gwamokCd,
    bunban: '${c.bunban}',
  );

  Future<List<AttendSession>> sessionsFor({
    required String year,
    required String hakgi,
    required String corsGb,
    required String gwamokCd,
    required String bunban,
  }) {
    final sem = _sem(year, hakgi);
    final course = demoCourses(
      sem,
    ).where((c) => c.gwamokCd == gwamokCd).firstOrNull;
    if (course == null) return demoDelay(const []);
    return demoDelay(_buildSessions(course, year, hakgi));
  }

  /// 인증번호 제출. 데모판은 숫자 4자리면 출석으로 처리한다.
  Future<AttendResult> submit({
    required AttendSession session,
    required String injeungNo,
    required String hakbeon,
  }) async {
    await demoDelay(null);
    if (!RegExp(r'^\d{4}$').hasMatch(injeungNo)) {
      return const AttendResult(
        ok: false,
        name: '',
        message: '인증번호는 숫자 4자리입니다 (데모: 아무 숫자나 입력)',
      );
    }
    _submitted.add('${session.gwamokCd}|${session.id}');
    return const AttendResult(
      ok: true,
      name: '',
      message: '출석 처리되었습니다 (데모: 이 기기에서만 표시)',
    );
  }

  static Semester _sem(String year, String hakgi) => Semester(
    year: year,
    hakgi: hakgi,
    hakgiNm: '$hakgi학기',
    jucha: 1,
  );

  /// 개강 주 월요일.
  static DateTime _week1Monday(String year, String hakgi) {
    final y = int.tryParse(year) ?? DateTime.now().year;
    final start = hakgi == '1' ? DateTime(y, 3, 2) : DateTime(y, 9, 1);
    return start.subtract(Duration(days: start.weekday - 1));
  }

  List<AttendSession> _buildSessions(Course c, String year, String hakgi) {
    final monday = _week1Monday(year, hakgi);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // 요일별로 슬롯을 묶어 하루 한 회차로 만든다.
    final byDay = <int, List<ClassSlot>>{};
    for (final s in c.slots) {
      (byDay[s.weekday] ??= []).add(s);
    }
    final out = <AttendSession>[];
    for (var week = 1; week <= 16; week++) {
      for (final MapEntry(key: wd, value: slots) in byDay.entries) {
        slots.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
        final day = monday.add(Duration(days: (week - 1) * 7 + wd - 1));
        final stt = slots.first.startMinutes;
        final end = slots.last.endMinutes;
        final jucha = week.toString().padLeft(2, '0');
        final ymd = _ymd(day);
        final id = '$jucha|$ymd|D$stt|${_hm(stt)}';

        String status;
        var input = '0';
        if (_submitted.contains('${c.gwamokCd}|$id')) {
          status = '출석';
        } else if (day.isBefore(today)) {
          // 결정적인 패턴: 과목·주차에 따라 가끔 지각·결석.
          final h = (c.gwamokCd.hashCode + week * 7 + wd) % 17;
          status = h == 0 ? '결석' : (h == 1 || h == 2 ? '지각' : '출석');
        } else {
          status = '미입력';
          if (day == today) input = '1';
        }

        out.add(
          AttendSession(
            raw: const {},
            ganguiJucha: jucha,
            juchaLabel: '$week',
            ganguiDt: ymd,
            dGanguiDt:
                '${ymd.substring(0, 4)}.${ymd.substring(4, 6)}.${ymd.substring(6)}'
                '(${'월화수목금토일'[wd - 1]}) ${_hmColon(stt)}',
            yoilGb: '${wd + 1}',
            gyosi: 'D$stt',
            sttTime: _hm(stt),
            endTime: _hm(end),
            hosilCd: c.room,
            siganpyoNm: slots.map((s) => s.code).join(','),
            chulgyeolNm: status,
            inputYn: input,
            gwamokCd: c.gwamokCd,
            gwamokNm: c.gwamokNm,
            professor: c.professor,
            corsGb: c.corsGb,
            bunban: int.tryParse(c.bunban) ?? 1,
            year: year,
            hakgi: hakgi,
          ),
        );
      }
    }
    out.sort((a, b) => a.id.compareTo(b.id));
    return out;
  }

  static String _ymd(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';
  static String _hm(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}${(m % 60).toString().padLeft(2, '0')}';
  static String _hmColon(int m) =>
      '${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
}

final attendClientProvider = Provider<AttendClient>((ref) => AttendClient());
