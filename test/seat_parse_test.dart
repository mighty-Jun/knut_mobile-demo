import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/library/seat_models.dart';

/// 실제 `210.119.152.17` 응답에서 따온 표본.
/// `/api/seat/configs` 의 개인정보 필드는 **파싱이 무시하는지 확인하려고**
/// 일부러 남겨 두되, 값은 실제 사람 것이 아닌 더미로 바꿨다.
const _roomsJson = '''
{"result":{"CODE":"200","items":[
 {"room_no":1,"name":"제1집중 학습 ZONE (콘센트)","floor_name":"3층","total_count":300,
  "usage_count":21,"remain_count":279,"cols":34,"rows":16,"wait_cnt":0,
  "open_time":"0500","close_time":"2359"},
 {"room_no":4,"name":"캐럴실","floor_name":"3층","total_count":12,
  "usage_count":6,"remain_count":6,"cols":3,"rows":14,"wait_cnt":2,
  "open_time":"0700","close_time":"2359"}],"itemsCount":2}}
''';

const _typesJson = '''
{"result":{"CODE":"200","items":[
 {"gubun":1,"seat_type":"이용가(칸막이)","name":"이용 가능","base_color":"#ffffff","seat_color":"#598935"},
 {"gubun":9,"seat_type":"이용불가","name":"이용 불가","base_color":"#a1a1a1","seat_color":"#6b6c68"},
 {"gubun":10,"seat_type":"이용중","name":"이용중","base_color":"#000000","seat_color":"#CE3235"}],"itemsCount":3}}
''';

const _configsJson = '''
{"result":{"CODE":"200","items":[
 {"room_no":1,"number":1,"x_pos":2,"y_pos":2,"seat_name":"1","seat_usage":"1",
  "seat_type":1,"use_type":1,"use_type_nm":"이용중","seat_return":1789216330000,
  "user_sex":" ","user_id":"99999999","user_name":"홍*동","user_age":"","phone":"01000000000"},
 {"room_no":1,"number":2,"x_pos":3,"y_pos":2,"seat_name":"2","seat_usage":"1",
  "seat_type":1,"use_type":0,"use_type_nm":"이용가능","seat_return":1788878941487,"user_sex":" "},
 {"room_no":1,"number":3,"x_pos":4,"y_pos":2,"seat_name":"3","seat_usage":"1",
  "seat_type":9,"use_type":0,"use_type_nm":"이용불가","user_sex":" "},
 {"room_no":4,"number":1,"x_pos":1,"y_pos":1,"seat_name":"C1","seat_usage":"1",
  "seat_type":1,"use_type":1,"use_type_nm":"이용중","user_sex":" "}],"itemsCount":4}}
''';

List<Map<String, dynamic>> _items(String raw) => [
  for (final e in ((jsonDecode(raw) as Map)['result'] as Map)['items'] as List)
    (e as Map).cast<String, dynamic>(),
];

SeatStatus _sample() => SeatStatus(
  libraryName: '한국교통대학교',
  rooms: [for (final j in _items(_roomsJson)) SeatRoom.fromJson(j)],
  types: [for (final j in _items(_typesJson)) SeatType.fromJson(j)],
);

/// `/api/seat/configs?room_no=N` 응답. 표본에는 두 열람실이 섞여 있는데,
/// 실제로는 한 열람실만 온다 — 걸러 내는 것은 호출 쪽 책임이다.
RoomSeats _seatsOf(int roomNo) => RoomSeats(
  roomNo: roomNo,
  seats: [
    for (final j in _items(_configsJson))
      if (j['room_no'] == roomNo) Seat.fromJson(j),
  ],
);

void main() {
  group('SeatRoom', () {
    test('열람실 필드와 이용률', () {
      final s = _sample();
      expect(s.rooms.length, 2);
      final r = s.rooms.first;
      expect(r.roomNo, 1);
      expect(r.name, '제1집중 학습 ZONE (콘센트)');
      expect(r.totalCount, 300);
      expect(r.remainCount, 279);
      expect(r.cols, 34);
      expect(r.rows, 16);
      expect(r.usageRate, closeTo(21 / 300, 1e-9));
    });

    test('총계는 열람실 합', () {
      final s = _sample();
      expect(s.totalCount, 312);
      expect(s.remainCount, 285);
    });

    test('빈 열람실이어도 이용률이 NaN 이 되지 않는다', () {
      final r = SeatRoom.fromJson(const {'room_no': 9, 'total_count': 0});
      expect(r.usageRate, 0);
    });
  });

  group('Seat', () {
    test('개인정보 필드는 읽지 않는다', () {
      // 모델에 user_* / phone 을 담는 자리가 아예 없다는 것을 직렬화로 확인한다.
      final encoded = jsonEncode(_seatsOf(1).toJson());
      expect(encoded.contains('99999999'), isFalse);
      expect(encoded.contains('홍*동'), isFalse);
      expect(encoded.contains('01000000000'), isFalse);
      expect(encoded.contains('user_'), isFalse);
      expect(encoded.contains('phone'), isFalse);
    });

    test('typeKey — 원본 room.min.js 의 분기 그대로', () {
      final seats = _seatsOf(1).seats;
      // seat_type 1 + use_type 1 → 이용중(10)
      expect(seats[0].typeKey, 10);
      expect(seats[0].inUse, isTrue);
      // seat_type 1 + use_type 0 → 이용가능(1)
      expect(seats[1].typeKey, 1);
      expect(seats[1].inUse, isFalse);
      // seat_type 이 1 이 아니면 그 값을 그대로 쓴다 (9 = 이용불가)
      expect(seats[2].typeKey, 9);
    });

    test('좌표는 1-based 로 그대로 온다', () {
      final seat = _seatsOf(1).seats.first;
      expect(seat.x, 2);
      expect(seat.y, 2);
      expect(seat.name, '1');
    });

    test('열람실별 좌석 수', () {
      expect(_seatsOf(1).seats.length, 3);
      expect(_seatsOf(4).seats.length, 1);
      expect(_seatsOf(99).seats, isEmpty);
    });
  });

  group('seat_return (반납예정)', () {
    // 표본의 원본 값. 22번 자리로 실측 확인한 규칙:
    //   use_type==1 → 미래 시각(반납예정)  ·  use_type==0 → 과거(직전 이용자 잔존값)
    test('이용중 좌석만 returnAt 을 준다', () {
      final seats = _seatsOf(1).seats;
      expect(seats[0].inUse, isTrue);
      expect(
        seats[0].returnAt,
        DateTime.fromMillisecondsSinceEpoch(1789216330000),
      );
      // 비어 있는데도 서버가 seat_return 을 채워 보낸다 → 버려야 한다.
      expect(seats[1].inUse, isFalse);
      expect(seats[1].returnMillis, 1788878941487);
      expect(seats[1].returnAt, isNull);
      // 필드가 아예 없는 좌석
      expect(seats[2].returnAt, isNull);
    });

    test('soonestFree 는 이용중 좌석 중 가장 이른 것', () {
      final seats = _seatsOf(1);
      expect(seats.soonestFree?.name, '1');
      // 전부 비어 있으면 null
      const empty = RoomSeats(roomNo: 9, seats: []);
      expect(empty.soonestFree, isNull);
    });

    test('fmtClock — 오늘/내일/그 이후', () {
      final now = DateTime(2026, 9, 12, 21, 39);
      expect(fmtClock(DateTime(2026, 9, 12, 23, 49), now: now), '23:49');
      expect(fmtClock(DateTime(2026, 9, 12, 5, 7), now: now), '05:07');
      expect(fmtClock(DateTime(2026, 9, 13, 1, 30), now: now), '내일 01:30');
      expect(fmtClock(DateTime(2026, 9, 15, 9, 0), now: now), '9/15 09:00');
    });

    test('fmtRemain', () {
      final now = DateTime(2026, 9, 12, 21, 39);
      expect(fmtRemain(DateTime(2026, 9, 12, 21, 53), now: now), '14분 남음');
      expect(fmtRemain(DateTime(2026, 9, 12, 23, 39), now: now), '2시간 남음');
      expect(
        fmtRemain(DateTime(2026, 9, 12, 23, 49), now: now),
        '2시간 10분 남음',
      );
      expect(fmtRemain(DateTime(2026, 9, 12, 21, 39), now: now), '곧 비움');
      expect(fmtRemain(DateTime(2026, 9, 12, 20, 0), now: now), '곧 비움');
    });
  });

  group('SeatType', () {
    test('base_color 는 바탕이 아니라 글자색이다', () {
      final t = _sample().typeByGubun[10]!;
      expect(t.name, '이용중');
      expect(t.seatColor, '#CE3235'); // 칸 배경
      expect(t.baseColor, '#000000'); // 칸 글자
    });
  });

  group('포맷 도우미', () {
    test('fmtHhmm', () {
      expect(fmtHhmm('0500'), '05:00');
      expect(fmtHhmm('2359'), '23:59');
      expect(fmtHhmm(''), '');
      expect(fmtHhmm('5:00'), '5:00');
    });

    test('parseHexColor', () {
      expect(parseHexColor('#598935'), 0xFF598935);
      expect(parseHexColor('598935'), 0xFF598935);
      expect(parseHexColor('#fff'), isNull);
      expect(parseHexColor(''), isNull);
      expect(parseHexColor('#zzzzzz'), isNull);
    });
  });

  test('캐시 왕복 (toJson → fromJson)', () {
    final before = _sample();
    final after = SeatStatus.fromJson(
      (jsonDecode(jsonEncode(before.toJson())) as Map).cast<String, dynamic>(),
    );
    expect(after.libraryName, before.libraryName);
    expect(after.rooms.length, before.rooms.length);
    expect(after.typeByGubun[10]!.seatColor, '#CE3235');
    expect(after.totalCount, before.totalCount);

    final seatsBefore = _seatsOf(1);
    final seatsAfter = RoomSeats.fromJson(
      (jsonDecode(jsonEncode(seatsBefore.toJson())) as Map)
          .cast<String, dynamic>(),
    );
    expect(seatsAfter.roomNo, 1);
    expect(seatsAfter.seats.length, seatsBefore.seats.length);
    expect(seatsAfter.seats.first.typeKey, 10);
    expect(seatsAfter.seats.first.returnAt, seatsBefore.seats.first.returnAt);
  });
}
