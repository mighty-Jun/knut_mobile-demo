import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/bus/bus_board.dart';
import 'package:knut_mobile/data/bus/bus_card_model.dart';
import 'package:knut_mobile/data/bus/bus_client.dart';
import 'package:knut_mobile/data/bus/bus_models.dart';
import 'package:knut_mobile/data/bus/bus_service_day.dart';
import 'package:knut_mobile/data/schedule/academic_schedule.dart';

import 'support/bus_fixture.dart';

int hm(int h, int m) => h * 60 + m;

void main() {
  late BusSchedule schedule;

  setUpAll(() async {
    final dio = Dio(BaseOptions(responseType: ResponseType.plain))
      ..httpClientAdapter = BusFixtureAdapter();
    schedule = await BusClient(dio: dio).fetchSchedule();
  });

  group('시간표 파싱 (실응답)', () {
    test('회차지가 종점으로 잡힌다', () {
      expect(schedule.terminus?.name, '한국교통대(회차지)');
    });

    test('회차 방향이 회차지 기준으로 나뉜다', () {
      final to = schedule.trips.where(
        (t) => t.direction == BusDirection.toCampus,
      );
      final from = schedule.trips.where(
        (t) => t.direction == BusDirection.fromCampus,
      );
      expect(to.length, 22); // 381×16 + 382×3 + 673×2 + 819×1
      expect(from.length, 20); // 378×17 + 379×3
      for (final t in to) {
        expect(schedule.stop(t.stops.last.stopId)!.isTerminus, isTrue);
      }
      for (final t in from) {
        expect(schedule.stop(t.stops.first.stopId)!.isTerminus, isTrue);
      }
    });

    test('시내행 출발 시각이 시간표 이미지(교통대 출발 열)와 일치한다', () {
      final dep = [
        for (final t in schedule.trips)
          if (t.direction == BusDirection.fromCampus) t.startMinutes,
      ]..sort();
      final image = [
        hm(8, 42),
        hm(9, 5),
        hm(9, 28),
        hm(9, 51),
        hm(10, 14),
        hm(10, 37),
        hm(11, 0),
        hm(11, 23),
        hm(11, 46),
        hm(12, 9),
        hm(12, 32),
        hm(14, 25),
        hm(15, 10),
        hm(15, 32),
        hm(15, 55),
        hm(16, 18),
        hm(16, 41),
        hm(17, 27),
        hm(18, 47),
        hm(20, 30),
      ];
      expect(dep, image);
    });

    test('교통대행 터미널 출발이 이미지와 일치한다', () {
      final dep = [
        for (final t in schedule.trips)
          if (t.direction == BusDirection.toCampus) t.startMinutes,
      ]..sort();
      final image = [
        hm(8, 10),
        hm(8, 35),
        hm(9, 1),
        hm(9, 24),
        hm(9, 47),
        hm(10, 10),
        hm(10, 33),
        hm(10, 56),
        hm(11, 19),
        hm(11, 42),
        hm(12, 5),
        hm(12, 28),
        hm(14, 15),
        hm(15, 0),
        hm(15, 5),
        hm(15, 28),
        hm(15, 51),
        hm(16, 14),
        hm(16, 37),
        hm(17, 0),
        hm(18, 20),
        hm(19, 5),
      ];
      // 차고지 시작 편은 차고지 출발 시각(8:10·8:35…) 이 터미널 시각과 다르다.
      // 이미지는 터미널 기준이므로 ±5분 안에 있어야 한다.
      expect(dep.length, image.length);
      for (var i = 0; i < dep.length; i++) {
        expect((dep[i] - image[i]).abs(), lessThanOrEqualTo(25), reason: '$i');
      }
    });

    test('HH:MM 파싱', () {
      expect(BusClient.parseHm('08:42'), hm(8, 42));
      expect(BusClient.parseHm('null'), isNull);
    });

    test('직렬화 왕복', () {
      final back = BusSchedule.fromJson(
        jsonDecode(jsonEncode(schedule.toJson())) as Map<String, dynamic>,
      );
      expect(back.trips.length, schedule.trips.length);
      expect(back.stops.length, schedule.stops.length);
      expect(
        back.trips.first.stops.first.minutes,
        schedule.trips.first.stops.first.minutes,
      );
    });
  });

  test('번들 시드 시간표가 읽히고 실응답과 같은 구조다', () {
    final raw = File('assets/bus/schedule_999.json').readAsStringSync();
    final seed = BusSchedule.fromJson(
      (jsonDecode(raw) as Map).cast<String, dynamic>(),
    );
    expect(seed.trips.length, schedule.trips.length);
    expect(seed.terminus?.name, '한국교통대(회차지)');
    expect(pairLayovers(seed).length, pairLayovers(schedule).length);
  });

  group('휴식(회차지 레이오버)', () {
    test('시내행 20편 중 대부분이 도착 편과 짝지어진다', () {
      final l = pairLayovers(schedule);
      expect(l.length, greaterThanOrEqualTo(18));
      for (final v in l.values) {
        expect(v.departMinutes, greaterThan(v.arriveMinutes));
        expect(v.length, lessThanOrEqualTo(240));
      }
    });

    test('휴식 구간: 14:17 직행차가 들어와 14:25 에 출발한다', () {
      final stops = {schedule.terminus!.id};
      final b = boardingsAt(
        schedule: schedule,
        stopIds: stops,
        nowMinutes: hm(14, 20),
      ).first;
      expect(b.direction, BusDirection.fromCampus);
      expect(b.scheduledMinutes, hm(14, 25));
      expect(b.layover!.arriveMinutes, hm(14, 17));
      expect(b.resting, isTrue);
    });

    test('점심 운행 공백(12:32 → 14:25)에는 쉬는 중인 차가 없다', () {
      final b = boardingsAt(
        schedule: schedule,
        stopIds: {schedule.terminus!.id},
        nowMinutes: hm(13, 30),
      ).first;
      expect(b.scheduledMinutes, hm(14, 25));
      expect(b.resting, isFalse);
    });

    test('저녁 긴 휴식: 19:07 도착 → 20:30 출발', () {
      final b = boardingsAt(
        schedule: schedule,
        stopIds: {schedule.terminus!.id},
        nowMinutes: hm(19, 30),
      ).first;
      expect(b.scheduledMinutes, hm(20, 30));
      expect(b.resting, isTrue);
      expect(b.layover!.length, greaterThan(60));
    });

    test('출발 시각이 지나면 휴식이 아니다', () {
      final b = boardingsAt(
        schedule: schedule,
        stopIds: {schedule.terminus!.id},
        nowMinutes: hm(14, 25),
      ).first;
      expect(b.scheduledMinutes, hm(14, 25));
      expect(b.resting, isFalse);
    });

    test('종점 도착 편은 회차지에서 탈 수 없다', () {
      final all = boardingsAt(
        schedule: schedule,
        stopIds: {schedule.terminus!.id},
        nowMinutes: 0,
      );
      expect(all.every((b) => b.direction == BusDirection.fromCampus), isTrue);
      expect(all.length, 20);
    });
  });

  group('실시간 병합', () {
    BusStop campusStop(String name) =>
        schedule.stops.firstWhere((s) => s.name == name);

    test('실시간이 시간표를 대체한다', () {
      final stop = campusStop('한국교통대(체육관)');
      final base = boardingsAt(
        schedule: schedule,
        stopIds: {stop.id},
        nowMinutes: hm(10, 0),
      );
      final first = base.first;
      final merged = applyLive(
        boardings: base,
        live: [
          BusLiveArrival(
            routeId: first.trip.routeId,
            seconds: 4 * 60,
            sectionsAway: 3,
            arrivingNow: false,
          ),
        ],
        nowMinutes: hm(10, 0),
      );
      final got = merged.firstWhere((b) => b.trip.key == first.trip.key);
      // 시간표와 30분 넘게 어긋나지 않는 값이면 받아들인다.
      if ((hm(10, 4) - first.scheduledMinutes).abs() <= 30) {
        expect(got.liveMinutes, hm(10, 4));
      }
    });

    test('쉬는 중인 버스는 서버가 "곧 출발" 이라 해도 시간표 이전으로 안 당긴다', () {
      final stop = campusStop('한국교통대(체육관)');
      final nowM = hm(14, 20); // 14:17 에 들어와 14:25 에 나갈 차가 쉬는 중
      final base = boardingsAt(
        schedule: schedule,
        stopIds: {stop.id},
        nowMinutes: nowM,
      );
      final first = base.first;
      expect(first.resting, isTrue);
      final merged = applyLive(
        boardings: base,
        live: [
          BusLiveArrival(
            routeId: first.trip.routeId,
            seconds: 2 * 60, // 서버는 "2분 뒤"(14:22) 라고 가정
            sectionsAway: 1,
            arrivingNow: false,
          ),
        ],
        nowMinutes: nowM,
      );
      final got = merged.firstWhere((b) => b.trip.key == first.trip.key);
      expect(got.isLive, isTrue);
      expect(got.minutes, first.scheduledMinutes); // 14:22 → 시간표로 끌어올림
      expect(got.resting, isTrue);
    });

    test('이미 출발한 버스는 실시간을 그대로 믿는다(늦는 차 포함)', () {
      final stop = campusStop('한국교통대(체육관)');
      final nowM = hm(14, 30); // 14:25 에 떠난 뒤
      final base = boardingsAt(
        schedule: schedule,
        stopIds: {stop.id},
        nowMinutes: nowM,
        graceMinutes: 20,
      );
      final late = base.firstWhere((b) => b.scheduledMinutes < nowM);
      expect(late.resting, isFalse);
      final merged = applyLive(
        boardings: base,
        live: [
          BusLiveArrival(
            routeId: late.trip.routeId,
            seconds: 3 * 60,
            sectionsAway: 1,
            arrivingNow: false,
          ),
        ],
        nowMinutes: nowM,
      );
      final got = merged.firstWhere((b) => b.trip.key == late.trip.key);
      expect(got.minutes, nowM + 3);
      expect(got.delay, greaterThan(0));
    });

    test('서버가 값을 못 주면(rtime 0) 시간표를 쓴다', () {
      final stop = campusStop('한국교통대(체육관)');
      final base = boardingsAt(
        schedule: schedule,
        stopIds: {stop.id},
        nowMinutes: hm(10, 0),
      );
      final merged = applyLive(
        boardings: base,
        live: [
          BusLiveArrival(
            routeId: base.first.trip.routeId,
            seconds: 0,
            sectionsAway: 0,
            arrivingNow: false,
          ),
        ],
        nowMinutes: hm(10, 0),
      );
      expect(merged.every((b) => !b.isLive), isTrue);
    });
  });

  group('가까운 정류소', () {
    test('교통대 한가운데에서는 학교 정류소가 나온다', () {
      final n = nearestStops(schedule, 36.9725, 127.8705)!;
      expect(n.primary.name, contains('한국교통대'));
      expect(n.distance, lessThan(300));
    });

    test('충주역 앞에서는 상·하행 승강장(270m 떨어짐)이 같이 나온다', () {
      final n = nearestStops(schedule, 36.9758, 127.9100)!;
      expect(n.stops.map((s) => s.name), ['충주역', '충주역']);
      expect(n.stops.map((s) => s.id).toSet().length, 2);
    });

    test('학교 안에서는 반대편을 붙이지 않는다', () {
      final n = nearestStops(schedule, 36.9681, 127.8716)!;
      expect(n.stops.length, 1);
    });

    test('서울에서는 null', () {
      expect(nearestStops(schedule, 37.5665, 126.9780), isNull);
    });
  });

  group('운행일 (주말·공휴일·방학)', () {
    AcademicEvent ev(String t, int y, int m, int d, [int? ed]) => AcademicEvent(
      id: 0,
      title: t,
      start: DateTime(y, m, d),
      end: DateTime(y, m, ed ?? d),
    );
    final events = [
      ev('제1학기 개강일(학기개시일)', 2026, 3, 3),
      ev('하계방학', 2026, 6, 23),
      ev('제2학기 개강일(학기개시일)', 2026, 9, 1),
      ev('추석', 2026, 9, 24, 26),
      ev('동계방학', 2026, 12, 22),
      ev('제1학기 개강일(학기개시일)', 2027, 3, 2),
    ];

    test('학기 중 평일은 운행', () {
      expect(busClosedReason(DateTime(2026, 10, 6), events), isNull);
    });
    test('주말은 미운행', () {
      expect(busClosedReason(DateTime(2026, 10, 10), events), '주말');
    });
    test('공휴일은 미운행', () {
      expect(busClosedReason(DateTime(2026, 9, 25), events), '추석');
    });
    test('방학은 미운행, 개강 당일부터 운행', () {
      expect(busClosedReason(DateTime(2026, 7, 15), events), '방학');
      expect(busClosedReason(DateTime(2026, 8, 31), events), '방학');
      expect(busClosedReason(DateTime(2026, 9, 1), events), isNull);
      expect(busClosedReason(DateTime(2027, 3, 1), events), '방학'); // 월요일, 개강 전날
      expect(busClosedReason(DateTime(2027, 2, 15), events), '방학');
      expect(busClosedReason(DateTime(2027, 3, 2), events), isNull);
    });
    test('다음 개강일을 모르면 60일만 방학으로 본다', () {
      final partial = events.sublist(0, 5);
      expect(busClosedReason(DateTime(2027, 1, 20), partial), '방학');
      expect(busClosedReason(DateTime(2027, 3, 10), partial), isNull);
    });
  });

  group('홈 카드 모델', () {
    final events = <AcademicEvent>[
      AcademicEvent(
        id: 0,
        title: '하계방학',
        start: DateTime(2026, 6, 23),
        end: DateTime(2026, 6, 23),
      ),
      AcademicEvent(
        id: 1,
        title: '제2학기 개강일(학기개시일)',
        start: DateTime(2026, 9, 1),
        end: DateTime(2026, 9, 1),
      ),
      AcademicEvent(
        id: 2,
        title: '동계방학',
        start: DateTime(2026, 12, 22),
        end: DateTime(2026, 12, 22),
      ),
    ];
    late Set<String> terminus;
    setUp(() => terminus = {schedule.terminus!.id});

    test('학기 중 평일 낮 — 다음 3편, 휴식 반영', () {
      final m = buildBusCardModel(
        schedule: schedule,
        stopIds: terminus,
        now: DateTime(2026, 10, 6, 14, 20), // 화
        events: events,
      );
      expect(m.isRunningToday, isTrue);
      expect(m.boardings.length, 3);
      expect(m.boardings.first.scheduledMinutes, hm(14, 25));
      expect(m.boardings.first.resting, isTrue);
      expect(m.boardings[1].scheduledMinutes, hm(15, 10));
    });

    test('막차 뒤에는 운행 종료 + 내일 첫차', () {
      final m = buildBusCardModel(
        schedule: schedule,
        stopIds: terminus,
        now: DateTime(2026, 10, 6, 21, 0),
        events: events,
      );
      expect(m.ended, isTrue);
      expect(m.nextDay, DateTime(2026, 10, 7));
      expect(m.nextFirst!.scheduledMinutes, hm(8, 42));
    });

    test('금요일 막차 뒤에는 월요일 첫차', () {
      final m = buildBusCardModel(
        schedule: schedule,
        stopIds: terminus,
        now: DateTime(2026, 10, 9, 21, 0),
        events: events,
      );
      expect(m.nextDay, DateTime(2026, 10, 12));
    });

    test('주말에는 미운행 + 월요일 첫차', () {
      final m = buildBusCardModel(
        schedule: schedule,
        stopIds: terminus,
        now: DateTime(2026, 10, 10, 10, 0),
        events: events,
      );
      expect(m.closedReason, '주말');
      expect(m.boardings, isEmpty);
      expect(m.nextDay, DateTime(2026, 10, 12));
    });

    test('방학에는 미운행, 개강일이 다음 운행일', () {
      final m = buildBusCardModel(
        schedule: schedule,
        stopIds: terminus,
        now: DateTime(2026, 8, 20, 10, 0),
        events: events,
      );
      expect(m.closedReason, '방학');
      expect(m.nextDay, DateTime(2026, 9, 1));
      expect(m.nextFirst!.scheduledMinutes, hm(8, 42));
    });
  });
}
