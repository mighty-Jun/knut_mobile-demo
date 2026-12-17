import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/common/now.dart';
import 'package:knut_mobile/core/cache/resource.dart';
import 'package:knut_mobile/data/bus/bus_models.dart';
import 'package:knut_mobile/data/bus/bus_repository.dart';
import 'package:knut_mobile/data/schedule/academic_schedule.dart';
import 'package:knut_mobile/features/bus/bus_card.dart';

import 'support/bus_fixture.dart';

Future<void> pump(
  WidgetTester tester, {
  required BusSchedule schedule,
  required DateTime now,
  List<BusLiveArrival> live = const [],
  List<AcademicEvent> events = const [],
  Resource<BusSchedule>? resource,
}) async {
  tester.view.physicalSize = const Size(360 * 3, 800 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        busScheduleProvider.overrideWith(
          (ref) => Stream.value(
            resource ?? ResourceData(schedule, DateTime(2026, 10, 6)),
          ),
        ),
        busLiveProvider.overrideWith((ref, key) => Stream.value(live)),
        busCalendarProvider.overrideWithValue(events),
        minuteTickProvider.overrideWith((ref) => Stream.value(now)),
      ],
      child: const MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: BusCard())),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();
}

void main() {
  late BusSchedule schedule;
  setUpAll(() async => schedule = await loadBusFixtureSchedule());

  testWidgets('휴식 중: 회차지에서 쉬는 시간이 보인다', (tester) async {
    await pump(tester, schedule: schedule, now: DateTime(2026, 10, 6, 14, 20));
    expect(find.text('시내버스 999'), findsOneWidget);
    expect(find.textContaining('한국교통대(회차지)'), findsWidgets);
    expect(find.textContaining('휴식 중'), findsOneWidget);
    expect(find.textContaining('14:17~14:25'), findsOneWidget);
    expect(find.text('5분 후'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('운행 공백: 점심때는 쉬는 차가 없고 다음 출발만', (tester) async {
    await pump(tester, schedule: schedule, now: DateTime(2026, 10, 6, 13, 30));
    expect(find.textContaining('휴식 중'), findsNothing);
    expect(find.text('55분 후'), findsOneWidget);
    expect(find.textContaining('14:25'), findsWidgets);
  });

  testWidgets('주말: 미운행 + 월요일 첫차', (tester) async {
    await pump(tester, schedule: schedule, now: DateTime(2026, 10, 10, 10, 0));
    expect(find.textContaining('오늘은 운행하지 않아요 (주말)'), findsOneWidget);
    expect(find.textContaining('10/12(월) 첫차 08:42'), findsOneWidget);
  });

  testWidgets('막차 뒤: 운행 종료', (tester) async {
    await pump(tester, schedule: schedule, now: DateTime(2026, 10, 6, 21, 0));
    expect(find.text('오늘 운행이 끝났어요'), findsOneWidget);
    expect(find.textContaining('10/7(수) 첫차 08:42'), findsOneWidget);
  });

  testWidgets('캐시가 있으면 갱신 실패여도 시간표를 보여 준다', (tester) async {
    await pump(
      tester,
      schedule: schedule,
      now: DateTime(2026, 10, 6, 10, 0),
      resource: ResourceError<BusSchedule>(
        const BusUnavailable('x'),
        schedule,
        DateTime(2026, 10, 1),
      ),
    );
    expect(find.text('버스 시간표를 불러오지 못했어요'), findsNothing);
    expect(find.textContaining('시내·터미널행'), findsWidgets);
  });

  testWidgets('캐시도 없이 실패하면 다시 시도', (tester) async {
    await pump(
      tester,
      schedule: schedule,
      now: DateTime(2026, 10, 6, 10, 0),
      resource: const ResourceError<BusSchedule>(BusUnavailable('x')),
    );
    expect(find.text('버스 시간표를 불러오지 못했어요'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
  });
}
