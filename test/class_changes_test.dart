import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/sugang/sugang_models.dart';
import 'package:knut_mobile/data/timetable/class_changes.dart';
import 'package:knut_mobile/data/timetable/gyosi_code.dart';

/// 휴강·보강 예시 응답.
/// 9/9(수) 휴강 → 9/11(금) 보강. 인공지능 응용 1행, 머신러닝 2행(교시별).
List<HyubogangRecord> _records() => [
  for (final r in jsonDecode(
    File('test/fixtures/hyubogang_2026_2.json').readAsStringSync(),
  ) as List)
    HyubogangRecord((r as Map).cast<String, dynamic>()),
];

/// 2022-1~2026-2 전자출결 회차에서 모은 **실측 37조합 전부**
/// (`D_GYOSI` | `STT_TIME`-`END_TIME` | `SIGANPYO_NM`).
const _observed = [
  ('101', '0900', '0950', '1A,1B'),
  ('102', '1000', '1050', '2A,2B'),
  ('103', '1100', '1150', '3A,3B'),
  ('104', '1200', '1250', '4A,4B'),
  ('105', '1300', '1350', '5A,5B'),
  ('106', '1400', '1450', '6A,6B'),
  ('107', '1500', '1550', '7A,7B'),
  ('108', '1600', '1650', '8A,8B'),
  ('109', '1700', '1750', '9A,9B'),
  ('111', '1800', '1850', '야1A,야1B'),
  ('112', '1855', '1945', '야2A,야2B'),
  ('113', '1950', '2040', '야3A,야3B'),
  ('114', '2045', '2135', '야4A,야4B'),
  ('115', '2140', '2230', '야5A,야5B'),
  ('201', '0930', '1020', '1B,2A'),
  ('202', '1030', '1120', '2B,3A'),
  ('205', '1330', '1420', '5B,6A'),
  ('206', '1430', '1520', '6B,7A'),
  ('207', '1530', '1620', '7B,8A'),
  ('208', '1630', '1720', '8B,9A'),
  ('211', '1830', '1920', '야1B,야2A'),
  ('212', '1925', '2015', '야2B,야3A'),
  ('213', '2020', '2110', '야3B,야4A'),
  ('214', '2115', '2205', '야4B,야5A'),
  ('215', '2210', '2300', '야5B,야6A'),
  ('A01', '0900', '1015', '1A,1B,2A'),
  ('A02', '1030', '1145', '2B,3A,3B'),
  ('A06', '1630', '1745', '8B,9A,9B'),
  ('A07', '1800', '1915', '야1A,야1B,야2A'),
  ('A08', '1925', '2040', '야2B,야3A,야3B'),
  ('B01', '0930', '1045', '1B,2A,2B'),
  ('B02', '1100', '1215', '3A,3B,4A'),
  ('C01', '1000', '1115', '2A,2B,3A'),
  ('C03', '1300', '1415', '5A,5B,6A'),
  ('C04', '1430', '1545', '6B,7A,7B'),
  ('C05', '1600', '1715', '8A,8B,9A'),
  ('C07', '1855', '2010', '야2A,야2B,야3A'),
];

String _hhmm(int m) =>
    '${(m ~/ 60).toString().padLeft(2, '0')}${(m % 60).toString().padLeft(2, '0')}';

void main() {
  group('교시 코드', () {
    test('실측 37조합 전부 일치', () {
      expect(_observed.length, 37);
      for (final (code, start, end, slots) in _observed) {
        final t = decodeGyosi(code);
        expect(t, isNotNull, reason: code);
        expect(_hhmm(t!.startMinutes), start, reason: code);
        expect(_hhmm(t.endMinutes), end, reason: code);
        expect(t.slots.join(','), slots, reason: code);
      }
    });

    test('D 는 C 보다 한 칸(30분) 늦게 시작 — 실측 없음, 규칙 연장', () {
      final d01 = decodeGyosi('D01')!;
      expect(d01.slots, ['2B', '3A', '3B']);
      expect(_hhmm(d01.startMinutes), '1030');
      expect(_hhmm(d01.endMinutes), '1145');
    });

    test('풀 수 없는 코드', () {
      for (final bad in ['', '110', '100', 'C00', '1', 'ABC', '3A']) {
        expect(decodeGyosi(bad), isNull, reason: bad);
      }
    });
  });

  group('휴보강 반영', () {
    test('보강일 — 교시 코드로 칸을 만들고 붙은 교시는 합친다', () {
      final c = buildDayChanges(
        records: _records(),
        day: DateTime(2026, 9, 11),
      );
      expect(c.cancelled, isEmpty);
      expect(c.makeups.map((m) => m.gwamokNm), ['인공지능 응용', '머신러닝']);

      final ai = c.makeups[0]; // C03
      expect(ai.startMinutes, 13 * 60);
      expect(ai.endMinutes, 14 * 60 + 15);
      expect(ai.room, '실습실 (113)');

      final ml = c.makeups[1]; // 206 + 207
      expect(ml.startMinutes, 14 * 60 + 30);
      expect(ml.endMinutes, 16 * 60 + 20);
    });

    test('휴강일 — 과목을 휴강으로 표시, 보강 칸은 없다', () {
      final c = buildDayChanges(records: _records(), day: DateTime(2026, 9, 9));
      expect(c.cancelled, {'D00103', 'D00104'});
      expect(c.makeups, isEmpty);
    });

    test('휴보강이 없는 날', () {
      final c = buildDayChanges(
        records: _records(),
        day: DateTime(2026, 9, 10),
      );
      expect(c.makeups, isEmpty);
      expect(c.cancelled, isEmpty);
    });

    test('교시 코드를 못 풀면 시각 없이 보강만', () {
      final broken = [
        for (final r in _records())
          HyubogangRecord({...r.raw, 'BOGANG_GYOSI': '???'}),
      ];
      final c = buildDayChanges(records: broken, day: DateTime(2026, 9, 11));
      expect(c.makeups.length, 2); // 머신러닝 2행이어도 과목당 1칸
      expect(c.makeups.every((m) => !m.timeKnown), isTrue);
    });
  });
}
