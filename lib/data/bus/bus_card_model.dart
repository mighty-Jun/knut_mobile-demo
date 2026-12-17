import '../schedule/academic_schedule.dart';
import 'bus_board.dart';
import 'bus_models.dart';
import 'bus_service_day.dart';

/// 홈 버스 카드가 그릴 내용. 위젯은 이 값만 보고 그린다.
class BusCardModel {
  const BusCardModel({
    this.boardings = const [],
    this.closedReason,
    this.ended = false,
    this.nextDay,
    this.nextFirst,
  });

  /// 곧 탈 수 있는 편 (가까운 순, 최대 [buildBusCardModel] 의 `limit`).
  final List<BusBoarding> boardings;

  /// 오늘 운행하지 않는 사유 (`주말`·`추석`·`방학`). 운행일이면 null.
  final String? closedReason;

  /// 운행일인데 오늘 막차가 지났다.
  final bool ended;

  /// 오늘 못 타면 다음에 타는 날과 그날 첫차.
  final DateTime? nextDay;
  final BusBoarding? nextFirst;

  bool get isRunningToday => closedReason == null && !ended;
}

BusCardModel buildBusCardModel({
  required BusSchedule schedule,
  required Set<String> stopIds,
  required DateTime now,
  required List<AcademicEvent> events,
  List<BusLiveArrival> live = const [],
  int limit = 3,
}) {
  final today = DateTime(now.year, now.month, now.day);
  final nowMinutes = now.hour * 60 + now.minute;

  BusCardModel withNext(BusCardModel base) {
    final (day, first) = _nextService(schedule, stopIds, today, events);
    return BusCardModel(
      boardings: base.boardings,
      closedReason: base.closedReason,
      ended: base.ended,
      nextDay: day,
      nextFirst: first,
    );
  }

  final closed = busClosedReason(today, events);
  if (closed != null) return withNext(BusCardModel(closedReason: closed));

  // 20분 전 편까지 후보에 둔다 — 늦게 오는 버스는 실시간이 알려 준다.
  final base = boardingsAt(
    schedule: schedule,
    stopIds: stopIds,
    nowMinutes: nowMinutes,
    graceMinutes: 20,
  );
  final merged = applyLive(boardings: base, live: live, nowMinutes: nowMinutes);
  if (merged.isEmpty) return withNext(const BusCardModel(ended: true));
  return BusCardModel(boardings: merged.take(limit).toList());
}

/// 내일부터 14일 안에서 운행하는 첫 날과 그날 첫차.
(DateTime?, BusBoarding?) _nextService(
  BusSchedule schedule,
  Set<String> stopIds,
  DateTime today,
  List<AcademicEvent> events,
) {
  for (var i = 1; i <= 14; i++) {
    final d = DateTime(today.year, today.month, today.day + i);
    if (busClosedReason(d, events) != null) continue;
    final all = boardingsAt(
      schedule: schedule,
      stopIds: stopIds,
      nowMinutes: 0,
    );
    return (d, all.isEmpty ? null : all.first);
  }
  return (null, null);
}
