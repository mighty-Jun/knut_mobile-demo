import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/timetable/course.dart';

void main() {
  group('parseGanguiTime', () {
    test('단일 요일 연속 슬롯', () {
      final s = parseGanguiTime('(월 1A,1B,2A,2B,3A,3B)');
      expect(s.length, 6);
      expect(s.first.weekday, 1);
      expect(s.first.code, '1A');
      expect(s.first.start.hour, 9);
      expect(s.first.start.minute, 0);
      expect(s[1].start.minute, 30); // 1B
    });

    test('여러 요일 그룹', () {
      final s = parseGanguiTime('(화 5A,5B,6A),(목 8A,8B,9A)');
      expect(s.where((x) => x.weekday == 2).length, 3);
      expect(s.where((x) => x.weekday == 4).length, 3);
      expect(s.firstWhere((x) => x.code == '5A').start.hour, 13);
    });

    test('빈/이상 문자열', () {
      expect(parseGanguiTime(''), isEmpty);
      expect(parseGanguiTime('()'), isEmpty);
    });
  });

  group('buildBlocks', () {
    Course c(String time) => Course(
      gwamokCd: 'X',
      gwamokNm: '과목',
      bunban: '1',
      corsGb: '1',
      professor: '교수',
      room: '방',
      credits: 3,
      isuNm: '전공',
      deptNm: '학과',
      rawTime: time,
      slots: parseGanguiTime(time),
      retake: false,
    );

    test('연속 슬롯 1블록으로 병합', () {
      final b = buildBlocks([c('(월 1A,1B,2A,2B,3A,3B)')]);
      expect(b.length, 1);
      expect(b.first.weekday, 1);
      expect(b.first.startMinutes, 9 * 60);
      expect(b.first.endMinutes, 12 * 60); // 3B(11:30)+30
    });

    test('떨어진 요일은 별도 블록', () {
      final b = buildBlocks([c('(화 5A,5B,6A),(목 8A,8B,9A)')]);
      expect(b.length, 2);
      expect(b.map((x) => x.weekday).toSet(), {2, 4});
    });

    test('블록 정렬: 요일→시작시각', () {
      final b = buildBlocks([c('(수 3A,3B)'), c('(월 5A,5B)'), c('(월 1A,1B)')]);
      expect(b.map((x) => x.weekday).toList(), [1, 1, 3]);
      expect(b[0].startMinutes < b[1].startMinutes, true);
    });
  });
}
