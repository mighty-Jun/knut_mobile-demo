import '../../data/semester/semester.dart';
import '../../data/timetable/course.dart';

/// 데모 학생의 수강 과목. 과목명·교수명·강의실은 모두 지어낸 값이다.
///
/// 시간 표기는 원래 앱과 같다: 30분 단위 슬롯(`1A`=09:00, `1B`=09:30 …).
List<Course> demoCourses(Semester sem) {
  final all = <Course>[
    _c('DM1001', '자료구조', '김민준', '공학관 (301)', 3, '전공필수',
        '(월 1A,1B,2A,2B),(수 1A,1B)', 42),
    _c('DM1002', '데이터베이스', '이서연', '공학관 (412)', 3, '전공선택',
        '(화 3A,3B,4A,4B),(목 3A,3B)', 38),
    _c('DM1003', '머신러닝 기초', '박지훈', '미래관 (205)', 3, '전공선택',
        '(월 5A,5B,6A,6B),(수 5A,5B)', 55),
    _c('DM1004', '모바일 프로그래밍', '최유진', '공학관 (118)', 3, '전공선택',
        '(화 6A,6B,7A,7B),(목 6A,6B)', 31),
    _c('DM1005', '확률과 통계', '정하늘', '과학관 (101)', 3, '전공기초',
        '(금 1A,1B,2A,2B,3A,3B)', 60),
    _c('DM2001', '글쓰기와 소통', '한도윤', '인문관 (210)', 2, '교양필수',
        '(목 1A,1B,2A,2B)', 25),
  ];
  // 다른 학기를 고르면 과목 몇 개만 바뀐 것처럼 보이게 한다.
  if (sem.hakgi == '1') return all.sublist(1);
  return all;
}

Course _c(
  String cd,
  String nm,
  String prof,
  String room,
  int credits,
  String isu,
  String time,
  int inwon,
) => Course(
  gwamokCd: cd,
  gwamokNm: nm,
  bunban: '1',
  corsGb: '1',
  professor: prof,
  room: room,
  credits: credits,
  isuNm: isu,
  deptNm: '컴퓨터공학과',
  rawTime: time,
  slots: parseGanguiTime(time),
  retake: false,
  totInwon: inwon,
);
