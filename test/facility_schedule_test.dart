import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/catalog/catalog_course.dart';
import 'package:knut_mobile/data/catalog/facility_schedule.dart';

CatalogCourse _course({
  String gwamokNm = '테스트과목',
  String bunban = '1',
  String gyosuNm = '',
  String timeNm = '',
  String roomNm = '',
  String pyegangYn = '개설',
}) => CatalogCourse(
  year: '2026',
  hakgi: '2',
  corsGb: '1',
  gwamokCd: 'G$gwamokNm$bunban',
  gwamokNm: gwamokNm,
  bunban: bunban,
  campusNm: '충주',
  hakgwaNm: '학과',
  isuNm: '전선',
  hakjeom: '3',
  haknyeon: '1',
  gyosuNm: gyosuNm,
  timeNm: timeNm,
  roomNm: roomNm,
  jehanInwon: 30,
  sinchInwon: 10,
  pyegangYn: pyegangYn,
  ganguiNm: '일반강좌',
);

void main() {
  group('distinctRooms / distinctProfessors', () {
    test('콤마로 붙은 값을 낱개로 쪼개고 중복 제거·정렬', () {
      final all = [
        _course(roomNm: 'IT관 (201), IT관 (217)', gyosuNm: '강동엽,박광우'),
        _course(roomNm: 'IT관 (201)', gyosuNm: '박광우'),
      ];
      expect(distinctRooms(all), ['IT관 (201)', 'IT관 (217)']);
      expect(distinctProfessors(all), ['강동엽', '박광우']);
    });

    test('폐강 강좌는 뺀다', () {
      final all = [
        _course(roomNm: 'IT관 (201)', gyosuNm: '김철수', pyegangYn: '폐강'),
      ];
      expect(distinctRooms(all), isEmpty);
      expect(distinctProfessors(all), isEmpty);
    });
  });

  group('roomBlocks', () {
    test('그룹 수 == 강의실 수면 그룹별로 짝지어 해당 강의실 시간만 포함', () {
      final all = [
        _course(
          gwamokNm: '복수강의실과목',
          timeNm: '(월 1A,1B),(목 3A)',
          roomNm: 'IT관 (201), IT관 (217)',
          gyosuNm: '박광우',
        ),
      ];
      final a = roomBlocks(all, 'IT관 (201)');
      expect(a, hasLength(1));
      expect(a.first.weekday, 1); // 월
      expect(a.first.startMinutes, 9 * 60);

      final b = roomBlocks(all, 'IT관 (217)');
      expect(b, hasLength(1));
      expect(b.first.weekday, 4); // 목
    });

    test('그룹 수와 강의실 수가 다르면 전체 시간을 포함(과다 표시)', () {
      final all = [
        _course(
          gwamokNm: '불일치과목',
          timeNm: '(월 1A,1B),(목 3A)',
          roomNm: 'IT관 (201), IT관 (217), IT관 (301)',
          gyosuNm: '박광우',
        ),
      ];
      final blocks = roomBlocks(all, 'IT관 (201)');
      expect(blocks, hasLength(2)); // 월+목 둘 다 포함
    });

    test('단일 강의실 강좌는 그대로', () {
      final all = [
        _course(
          gwamokNm: '단일강의실과목',
          timeNm: '(화 5A,5B,6A)',
          roomNm: '테크노관 (202)',
          gyosuNm: '박성준',
        ),
      ];
      final blocks = roomBlocks(all, '테크노관 (202)');
      expect(blocks, hasLength(1));
      expect(blocks.first.course.gwamokNm, '단일강의실과목');
    });

    test('폐강 강좌는 제외', () {
      final all = [
        _course(
          timeNm: '(월 1A)',
          roomNm: 'IT관 (201)',
          pyegangYn: '폐강',
        ),
      ];
      expect(roomBlocks(all, 'IT관 (201)'), isEmpty);
    });
  });

  group('professorBlocks', () {
    test('팀티칭 강좌는 담당 교수 모두에게 전체 시간이 잡힌다', () {
      final all = [
        _course(
          gwamokNm: '팀티칭과목',
          timeNm: '(수 2A,2B)',
          roomNm: '건축관 (105)',
          gyosuNm: '강동엽,박광우',
        ),
      ];
      final a = professorBlocks(all, '강동엽');
      final b = professorBlocks(all, '박광우');
      expect(a, hasLength(1));
      expect(b, hasLength(1));
      expect(a.first.weekday, b.first.weekday);
    });

    test('해당없는 교수는 빈 목록', () {
      final all = [
        _course(timeNm: '(수 2A)', roomNm: '건축관 (105)', gyosuNm: '박광우'),
      ];
      expect(professorBlocks(all, '없는사람'), isEmpty);
    });
  });

  group('blockAt', () {
    test('요일·시간이 걸치면 그 블록을 반환', () {
      final all = [
        _course(timeNm: '(화 5A,5B,6A)', roomNm: '테크노관 (202)', gyosuNm: '박성준'),
      ];
      final blocks = roomBlocks(all, '테크노관 (202)');
      // 화요일 13:10 (5A=13:00 시작)
      final now = DateTime(2026, 9, 22, 13, 10); // 2026-09-22 = 화요일
      expect(now.weekday, DateTime.tuesday);
      expect(blockAt(blocks, now)?.course.gwamokNm, '테스트과목');
    });

    test('시간대가 안 맞으면 null', () {
      final all = [
        _course(timeNm: '(화 5A,5B,6A)', roomNm: '테크노관 (202)'),
      ];
      final blocks = roomBlocks(all, '테크노관 (202)');
      final now = DateTime(2026, 9, 22, 8, 0);
      expect(blockAt(blocks, now), isNull);
    });
  });
}
