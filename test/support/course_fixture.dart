import 'package:knut_mobile/data/timetable/course.dart';

/// 테스트용 과목 한 건. 시간 문자열(`(월 1A,1B)`)만 실제로 쓰인다.
Course testCourse(String cd, String nm, String time, {String room = ''}) =>
    Course(
      gwamokCd: cd,
      gwamokNm: nm,
      bunban: '1',
      corsGb: '1',
      professor: '',
      room: room,
      credits: 3,
      isuNm: '',
      deptNm: '',
      rawTime: time,
      slots: parseGanguiTime(time),
      retake: false,
    );
