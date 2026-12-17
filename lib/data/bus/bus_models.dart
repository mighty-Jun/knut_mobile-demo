/// 999번 버스 모델. 원천은 충주시 버스정보시스템(BIS, its.chungju.go.kr/bis) 의
/// 공개 JSON — 로그인 없음.
library;

/// 학교 기준 진행 방향.
enum BusDirection {
  /// 터미널 → 교통대 (회차지에서 끝난다).
  toCampus('교통대행'),

  /// 교통대 회차지 → 터미널·시내 (회차지에서 시작한다).
  fromCampus('시내·터미널행');

  const BusDirection(this.label);
  final String label;
}

class BusStop {
  const BusStop({
    required this.id,
    required this.name,
    required this.lat,
    required this.lng,
  });

  final String id;
  final String name;
  final double lat;
  final double lng;

  /// 학교 꼭대기 종점. 버스가 여기서 쉬었다가 다시 출발한다.
  bool get isTerminus => name.contains('회차지');

  factory BusStop.fromJson(Map<String, dynamic> j) => BusStop(
    id: j['id'] as String,
    name: j['name'] as String,
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'lat': lat,
    'lng': lng,
  };
}

/// 한 회차가 한 정류소를 지나는 시각 (자정부터의 분).
class BusStopTime {
  const BusStopTime(this.stopId, this.minutes);
  final String stopId;
  final int minutes;
}

/// 한 회차(노선 × 배차순번). 정류소를 지나는 순서대로 시각이 있다.
class BusTrip {
  const BusTrip({
    required this.routeId,
    required this.ord,
    required this.direction,
    required this.stops,
  });

  final String routeId;
  final int ord;
  final BusDirection direction;
  final List<BusStopTime> stops;

  String get key => '$routeId#$ord';

  int get startMinutes => stops.first.minutes;
  int get endMinutes => stops.last.minutes;

  /// 이 회차에서 [stopId] 를 타고 갈 수 있는 시각. 종점은 내리는 곳이라 null.
  int? boardingAt(String stopId) {
    for (var i = 0; i < stops.length - 1; i++) {
      if (stops[i].stopId == stopId) return stops[i].minutes;
    }
    return null;
  }

  int? timeAt(String stopId) {
    for (final s in stops) {
      if (s.stopId == stopId) return s.minutes;
    }
    return null;
  }

  factory BusTrip.fromJson(Map<String, dynamic> j) => BusTrip(
    routeId: j['routeId'] as String,
    ord: (j['ord'] as num).toInt(),
    direction: BusDirection.values.byName(j['dir'] as String),
    stops: [
      for (final s in (j['stops'] as List))
        BusStopTime((s as List)[0] as String, (s[1] as num).toInt()),
    ],
  );

  Map<String, dynamic> toJson() => {
    'routeId': routeId,
    'ord': ord,
    'dir': direction.name,
    'stops': [
      for (final s in stops) [s.stopId, s.minutes],
    ],
  };
}

/// 999번 전체 시간표 (평일). 노선 6개 · 회차 40여 개.
class BusSchedule {
  const BusSchedule({required this.stops, required this.trips});

  final List<BusStop> stops;
  final List<BusTrip> trips;

  BusStop? stop(String id) {
    for (final s in stops) {
      if (s.id == id) return s;
    }
    return null;
  }

  BusStop? get terminus {
    for (final s in stops) {
      if (s.isTerminus) return s;
    }
    return null;
  }

  /// 누군가 탈 수 있는 정류소만 (종점 전용 정류소 제외).
  List<BusStop> get boardableStops {
    final ids = {
      for (final t in trips)
        for (var i = 0; i < t.stops.length - 1; i++) t.stops[i].stopId,
    };
    return [
      for (final s in stops)
        if (ids.contains(s.id)) s,
    ];
  }

  factory BusSchedule.fromJson(Map<String, dynamic> j) => BusSchedule(
    stops: [
      for (final s in (j['stops'] as List))
        BusStop.fromJson((s as Map).cast<String, dynamic>()),
    ],
    trips: [
      for (final t in (j['trips'] as List))
        BusTrip.fromJson((t as Map).cast<String, dynamic>()),
    ],
  );

  Map<String, dynamic> toJson() => {
    'stops': [for (final s in stops) s.toJson()],
    'trips': [for (final t in trips) t.toJson()],
  };
}

/// 정류소 도착정보 한 줄 (노선당 가장 가까운 버스 1대). 실시간이다.
class BusLiveArrival {
  const BusLiveArrival({
    required this.routeId,
    required this.seconds,
    required this.sectionsAway,
    required this.arrivingNow,
  });

  final String routeId;

  /// 도착까지 남은 초. 0 이하면 서버가 값을 못 준 것(운행 전·대기 중).
  final int seconds;
  final int sectionsAway;
  final bool arrivingNow;

  /// 서버가 쓸 만한 값을 줬나. 공식 화면도 `rtime > 0` 이 아니면 "출발예정"으로 바꾼다.
  bool get isValid => arrivingNow || seconds > 0;
}

/// BIS 에 닿지 못했을 때.
class BusUnavailable implements Exception {
  const BusUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}
