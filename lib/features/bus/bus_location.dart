import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../data/bus/bus_board.dart';
import '../../data/bus/bus_models.dart';
import '../../data/bus/bus_repository.dart';

enum BusLocationStatus {
  /// 아직 위치를 물어보지 않았다 (권한도 없다).
  idle,
  locating,
  ok,

  /// 사용자가 권한을 거절했다. 다시 물어볼 수 있다.
  denied,

  /// "다시 묻지 않음". 설정 앱에서만 풀 수 있다.
  deniedForever,

  /// 기기의 위치 서비스가 꺼져 있다.
  serviceOff,
  failed,
}

class BusLocationState {
  const BusLocationState(this.status, [this.lat, this.lng]);
  final BusLocationStatus status;
  final double? lat;
  final double? lng;

  bool get hasFix => status == BusLocationStatus.ok && lat != null;
}

/// 내 위치 → 가장 가까운 정류소.
///
/// 좌표는 **메모리에만** 둔다 — 디스크에 쓰지도, 서버로 보내지도 않는다. 정류소
/// 거리는 기기 안에서 계산한다.
///
/// 권한 창은 사용자가 버튼을 눌렀을 때만 띄운다. 이미 허용돼 있으면 카드가 뜰 때
/// 조용히 위치를 잡는다.
class BusLocationController extends Notifier<BusLocationState> {
  @override
  BusLocationState build() => const BusLocationState(BusLocationStatus.idle);

  /// 이미 허용돼 있을 때만. 권한 창을 띄우지 않는다.
  Future<void> locateIfPermitted() async {
    if (state.status == BusLocationStatus.locating || state.hasFix) return;
    try {
      final p = await Geolocator.checkPermission();
      if (p == LocationPermission.always ||
          p == LocationPermission.whileInUse) {
        await _locate();
      }
    } catch (_) {
      // 조용히 — 기본 정류소로 계속 동작한다.
    }
  }

  /// 사용자가 "내 위치" 를 눌렀다. 필요하면 권한을 묻는다.
  Future<void> request() async {
    state = const BusLocationState(BusLocationStatus.locating);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        state = const BusLocationState(BusLocationStatus.serviceOff);
        return;
      }
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      switch (p) {
        case LocationPermission.denied:
        case LocationPermission.unableToDetermine:
          state = const BusLocationState(BusLocationStatus.denied);
          return;
        case LocationPermission.deniedForever:
          state = const BusLocationState(BusLocationStatus.deniedForever);
          return;
        case LocationPermission.always:
        case LocationPermission.whileInUse:
          await _locate();
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[bus] 위치 실패: $e');
      state = const BusLocationState(BusLocationStatus.failed);
    }
  }

  Future<void> _locate() async {
    state = const BusLocationState(BusLocationStatus.locating);
    // 마지막 위치가 있으면 먼저 보여 주고(즉시), 새 위치로 바로잡는다.
    final last = await Geolocator.getLastKnownPosition();
    if (last != null) {
      state = BusLocationState(
        BusLocationStatus.ok,
        last.latitude,
        last.longitude,
      );
    }
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          // 정류소 간격(수십~수백 m)을 가르기엔 이 정도면 되고 배터리도 덜 쓴다.
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 10),
        ),
      );
      state = BusLocationState(
        BusLocationStatus.ok,
        pos.latitude,
        pos.longitude,
      );
    } catch (e) {
      if (kDebugMode) debugPrint('[bus] 현재 위치 실패: $e');
      if (!state.hasFix) {
        state = const BusLocationState(BusLocationStatus.failed);
      }
    }
  }

  Future<void> openSettings() async {
    if (state.status == BusLocationStatus.serviceOff) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}

final busLocationProvider =
    NotifierProvider<BusLocationController, BusLocationState>(
      BusLocationController.new,
    );

/// 사용자가 목록에서 직접 고른 정류소 id. null 이면 위치(또는 기본값)를 따른다.
class _ManualStop extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? id) => state = id;
}

final busManualStopProvider = NotifierProvider<_ManualStop, String?>(
  _ManualStop.new,
);

enum BusFocusSource { location, manual, fallback }

/// 지금 화면이 보여 줄 정류소(들).
class BusFocus {
  const BusFocus({required this.stops, required this.source, this.distance});
  final List<BusStop> stops;
  final BusFocusSource source;

  /// [BusFocusSource.location] 일 때 가장 가까운 정류소까지 거리(m).
  final double? distance;

  Set<String> get ids => {for (final s in stops) s.id};

  /// 정류소 id 를 쉼표로 이은 것 — `busLiveProvider` family 키.
  String get key => (ids.toList()..sort()).join(',');
}

/// 우선순위: 직접 고름 > 내 위치 > 회차지(학교 꼭대기).
final busFocusProvider = Provider<BusFocus?>((ref) {
  final schedule = ref.watch(busScheduleProvider).valueOrNull?.value;
  if (schedule == null) return null;

  final manual = ref.watch(busManualStopProvider);
  if (manual != null) {
    final s = schedule.stop(manual);
    if (s != null) {
      return BusFocus(stops: [s], source: BusFocusSource.manual);
    }
  }

  final loc = ref.watch(busLocationProvider);
  if (loc.hasFix) {
    final n = nearestStops(schedule, loc.lat!, loc.lng!);
    if (n != null) {
      return BusFocus(
        stops: n.stops,
        source: BusFocusSource.location,
        distance: n.distance,
      );
    }
  }

  final t = schedule.terminus;
  if (t == null) return null;
  return BusFocus(stops: [t], source: BusFocusSource.fallback);
});
