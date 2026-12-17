import 'dart:math' as math;

import 'bus_models.dart';

/// 학교 회차지에서 버스가 쉬는 시간.
///
/// 버스는 교통대행으로 들어와 회차지에 서고, 한참 쉰 뒤 같은 차가 시내행으로 나간다.
/// 시간표 이미지의 "교통대 도착 → 교통대 출발" 이 이 구간이다
/// (한 줄이 한 대). 낮 12:46→14:25, 저녁 19:22→20:30 처럼 길게 쉬기도 한다.
class BusLayover {
  const BusLayover({required this.arriveMinutes, required this.departMinutes});
  final int arriveMinutes;
  final int departMinutes;

  bool isResting(int nowMinutes) =>
      nowMinutes >= arriveMinutes && nowMinutes < departMinutes;

  int get length => departMinutes - arriveMinutes;
}

/// 시내행 회차마다 "그 버스가 언제 회차지에 들어와 쉬기 시작했나".
///
/// 도착 편과 출발 편은 시간표에 짝이 적혀 있지 않다. 출발 편마다 그 시각 직전에
/// 도착한 (아직 짝 없는) 편을 붙인다 — 이미지의 줄 대응과 같다. 4시간을 넘게 앞선
/// 도착은 같은 차로 보지 않는다.
Map<String, BusLayover> pairLayovers(BusSchedule schedule) {
  final arrivals = [
    for (final t in schedule.trips)
      if (t.direction == BusDirection.toCampus) t.endMinutes,
  ]..sort();
  final departures = [
    for (final t in schedule.trips)
      if (t.direction == BusDirection.fromCampus) t,
  ]..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

  final used = <int>{}; // arrivals 인덱스
  final out = <String, BusLayover>{};
  for (final d in departures) {
    var pick = -1;
    for (var i = 0; i < arrivals.length; i++) {
      if (used.contains(i)) continue;
      if (arrivals[i] <= d.startMinutes) pick = i; // 가장 늦은 도착
    }
    if (pick < 0) continue;
    if (d.startMinutes - arrivals[pick] > 240) continue;
    used.add(pick);
    out[d.key] = BusLayover(
      arriveMinutes: arrivals[pick],
      departMinutes: d.startMinutes,
    );
  }
  return out;
}

/// 한 정류소에서 탈 수 있는 한 편.
class BusBoarding {
  const BusBoarding({
    required this.trip,
    required this.stop,
    required this.scheduledMinutes,
    this.liveMinutes,
    this.layover,
    this.resting = false,
    this.arrivingNow = false,
  });

  final BusTrip trip;
  final BusStop stop;

  /// 시간표상 이 정류소 통과 시각 (자정부터의 분).
  final int scheduledMinutes;

  /// 실시간 예상 시각. 서버가 값을 못 주면 null → 시간표를 쓴다.
  final int? liveMinutes;

  /// 시내행이면 이 버스의 회차지 휴식. 시내행이 아니거나 짝을 못 찾으면 null.
  final BusLayover? layover;

  /// 지금 이 버스가 회차지에서 쉬는 중.
  final bool resting;

  /// 서버가 "곧 도착" 을 알림.
  final bool arrivingNow;

  bool get isLive => liveMinutes != null;

  /// 화면이 쓸 기준 시각.
  int get minutes => liveMinutes ?? scheduledMinutes;

  BusDirection get direction => trip.direction;

  /// 실시간이 시간표보다 얼마나 늦나(+) / 빠르나(-). 실시간이 없으면 0.
  int get delay => liveMinutes == null ? 0 : liveMinutes! - scheduledMinutes;
}

/// [stopIds] 에서 [nowMinutes] 이후 탈 수 있는 편을 시각순으로.
///
/// - 시간표만으로 만든 목록이다. 실시간은 [applyLive] 가 얹는다.
/// - [graceMinutes] 만큼 지난 편도 넣는다 — 실시간이 "늦는 중" 을 알려 줄 수 있어서.
///   [applyLive] 가 안 쓴 지난 편은 [upcomingOnly] 로 걷어 낸다.
List<BusBoarding> boardingsAt({
  required BusSchedule schedule,
  required Set<String> stopIds,
  required int nowMinutes,
  int graceMinutes = 0,
}) {
  final layovers = pairLayovers(schedule);
  final out = <BusBoarding>[];
  for (final t in schedule.trips) {
    for (final id in stopIds) {
      final at = t.boardingAt(id);
      if (at == null || at < nowMinutes - graceMinutes) continue;
      final stop = schedule.stop(id);
      if (stop == null) continue;
      final lay = layovers[t.key];
      out.add(
        BusBoarding(
          trip: t,
          stop: stop,
          scheduledMinutes: at,
          layover: lay,
          // 회차지에서 아직 출발하지 않은 시내행은 그 자리에서 쉬는 중이다.
          resting: lay != null && lay.isResting(nowMinutes),
        ),
      );
    }
  }
  out.sort((a, b) => a.scheduledMinutes.compareTo(b.scheduledMinutes));
  return out;
}

/// 실시간 도착정보를 얹는다.
///
/// 도착정보는 노선(routeId)당 1대뿐이고 어느 회차인지 알려 주지 않는다. 같은 노선의
/// 가장 이른 회차(지난 편 포함)에 붙인다.
///
/// **휴식 보정**: 쉬는 중인 버스는 서버가 "지금 출발한다" 고 가정한 시각을 줄 수 있다.
/// 버스는 쉬는 시간이 끝나기 전엔 떠나지 않으므로, 쉬는 중이면 시간표 이전 시각을
/// 받아들이지 않는다. 이미 출발한 뒤라면 실시간을 그대로 믿는다(일찍 달릴 수도 있다).
List<BusBoarding> applyLive({
  required List<BusBoarding> boardings,
  required List<BusLiveArrival> live,
  required int nowMinutes,
}) {
  final byRoute = {for (final l in live) l.routeId: l};
  final attached = <String>{};
  final out = <BusBoarding>[];

  for (final b in boardings) {
    final l = byRoute[b.trip.routeId];
    if (l == null ||
        !l.isValid ||
        attached.contains('${b.trip.routeId}@${b.stop.id}')) {
      out.add(b);
      continue;
    }
    attached.add('${b.trip.routeId}@${b.stop.id}');

    var eta = nowMinutes + (l.arrivingNow ? 0 : (l.seconds / 60).ceil());
    // 시간표와 30분 넘게 어긋나면 다른 편의 값이다 — 버린다.
    if ((eta - b.scheduledMinutes).abs() > 30) {
      out.add(b);
      continue;
    }
    if (b.resting) eta = math.max(eta, b.scheduledMinutes);
    out.add(
      BusBoarding(
        trip: b.trip,
        stop: b.stop,
        scheduledMinutes: b.scheduledMinutes,
        liveMinutes: eta,
        layover: b.layover,
        resting: b.resting,
        arrivingNow: l.arrivingNow && !b.resting,
      ),
    );
  }
  return upcomingOnly(out, nowMinutes);
}

/// 지난 편을 걷어 낸다. 실시간이 붙은 편은 시각이 지났어도 남긴다(늦는 버스).
List<BusBoarding> upcomingOnly(List<BusBoarding> all, int nowMinutes) {
  final kept = [
    for (final b in all)
      if (b.minutes >= nowMinutes || b.isLive) b,
  ]..sort((a, b) => a.minutes.compareTo(b.minutes));
  return kept;
}

/// 두 점 사이 거리(m). 정류소 찾기에는 이 정밀도면 충분하다.
double distanceMeters(double lat1, double lng1, double lat2, double lng2) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(a));
}

/// 내 위치에서 가장 가까운 정류소와, 길 건너 반대 방향 승강장.
class NearestStops {
  const NearestStops({required this.stops, required this.distance});

  /// 가장 가까운 것 먼저. 반대편 승강장이 있으면 뒤에 하나 붙는다.
  final List<BusStop> stops;

  /// 가장 가까운 정류소까지 거리(m).
  final double distance;

  BusStop get primary => stops.first;
}

/// 정류소 이름에서 `(…)` 를 뗀 것. `충주역` 처럼 상·하행이 같은 이름을 쓴다.
String busStopBaseName(String name) =>
    name.replaceAll(RegExp(r'\(.*'), '').trim();

/// [maxMeters] 보다 멀면 null — 서울에 있는 사람에게 충주 정류소를 권하지 않는다.
///
/// 상·하행 승강장은 길 양쪽에 따로 있고 **생각보다 멀다**(충주역 270m). 어느 쪽에
/// 서 있는지 알 수 없으니, 학교 밖 정류소는 같은 이름의 반대편 승강장
/// ([oppositeMeters] 이내)을 같이 돌려준다. 학교 안 정류소는 반대편이 "학교 안에서
/// 올라가는 차" 라 섞으면 오히려 헷갈려서 붙이지 않는다.
NearestStops? nearestStops(
  BusSchedule schedule,
  double lat,
  double lng, {
  double maxMeters = 3000,
  double oppositeMeters = 400,
}) {
  final ranked = [
    for (final s in schedule.boardableStops)
      (s, distanceMeters(lat, lng, s.lat, s.lng)),
  ]..sort((a, b) => a.$2.compareTo(b.$2));
  if (ranked.isEmpty || ranked.first.$2 > maxMeters) return null;

  final nearest = ranked.first.$1;
  final stops = [nearest];
  if (!nearest.name.contains('한국교통대')) {
    final base = busStopBaseName(nearest.name);
    for (final r in ranked) {
      final s = r.$1;
      if (s.id == nearest.id || busStopBaseName(s.name) != base) continue;
      if (distanceMeters(nearest.lat, nearest.lng, s.lat, s.lng) >
          oppositeMeters) {
        continue;
      }
      stops.add(s);
      break;
    }
  }
  return NearestStops(stops: stops, distance: ranked.first.$2);
}
