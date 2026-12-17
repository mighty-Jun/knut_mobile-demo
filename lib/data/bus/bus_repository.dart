import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/now.dart';
import '../../core/cache/cache_providers.dart';
import '../../core/cache/resource.dart';
import '../../core/cache/swr.dart';
import '../schedule/academic_schedule.dart';
import '../schedule/academic_schedule_repository.dart';
import 'bus_client.dart';
import 'bus_models.dart';

final busClientProvider = Provider<BusClient>((_) => BusClient());

/// 999번 시간표. 일주일에 한 번 받는 정적 자료(`Freshness.static_`)라 캐시를 즉시
/// 보여 주고 뒤에서 갱신한다. 로그인이 필요 없어 auth 게이트가 없다.
///
/// **첫 실행에는 번들 시간표(시드)를 먼저 보여 준다.** BIS 는 요청 하나에 2~3초가
/// 걸리고 사실상 직렬이라 시간표 전체(요청 54건)를 받는 데 수십 초가 든다 — 그동안
/// 빈 카드를 보여 줄 수 없다. 시드는 받아 둔 시점의 시간표라 낡았을 수 있어, 갱신이
/// 끝나면 곧바로 교체된다(실패해도 시드로 계속 동작).
class BusRepository {
  BusRepository(this._ref);
  final Ref _ref;

  static const seedAsset = 'assets/bus/schedule_999.json';

  Stream<Resource<BusSchedule>> watch({bool force = false}) async* {
    BusSchedule? seed;
    await for (final r in _swr(force)) {
      if (r.value != null) {
        yield r;
        continue;
      }
      seed ??= await _loadSeed();
      if (seed == null) {
        yield r;
      } else if (r is ResourceError<BusSchedule>) {
        yield ResourceError<BusSchedule>(r.error, seed);
      } else {
        yield ResourceLoading<BusSchedule>(seed);
      }
    }
  }

  Stream<Resource<BusSchedule>> _swr(bool force) => swr<BusSchedule>(
    db: _ref.read(appDbProvider),
    key: 'bus/999/schedule',
    freshness: Freshness.static_,
    forceRefresh: force,
    fetch: _ref.read(busClientProvider).fetchSchedule,
    encode: (s) => s.toJson(),
    decode: (j) => BusSchedule.fromJson((j as Map).cast<String, dynamic>()),
  );

  Future<BusSchedule?> _loadSeed() async {
    try {
      final raw = await rootBundle.loadString(seedAsset);
      return BusSchedule.fromJson(
        (jsonDecode(raw) as Map).cast<String, dynamic>(),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> refresh() => watch(force: true).drain<void>();
}

final busRepositoryProvider = Provider<BusRepository>(BusRepository.new);

final busScheduleProvider = StreamProvider<Resource<BusSchedule>>((ref) async* {
  yield* ref.watch(busRepositoryProvider).watch();
});

/// 정류소 [stopIds](쉼표로 이은 문자열 — family 키로 쓰려고) 의 실시간 도착정보.
/// 화면이 떠 있는 동안만 30초마다 다시 받는다.
///
/// 실시간은 덤이다: 실패해도 빈 목록을 내보낸다 → 화면은 시간표로 계속 동작한다.
final busLiveProvider = StreamProvider.autoDispose
    .family<List<BusLiveArrival>, String>((ref, stopIds) async* {
      final client = ref.watch(busClientProvider);
      final ids = stopIds.split(',').where((s) => s.isNotEmpty).toList();

      Future<List<BusLiveArrival>> once() async {
        try {
          final lists = await Future.wait([
            for (final id in ids) client.fetchLive(id),
          ]);
          return [for (final l in lists) ...l];
        } catch (_) {
          return const [];
        }
      }

      yield await once();
      yield* Stream.periodic(const Duration(seconds: 30))
          .asyncMap((_) => once());
    });

/// 방학·휴일 판단에 쓸 학사일정 (올해 + 내년).
final busCalendarProvider = Provider<List<AcademicEvent>>((ref) {
  final now = ref.watch(minuteTickProvider).valueOrNull ?? knutNow();
  return [
    for (final y in {now.year, now.year + 1})
      ...?ref.watch(academicScheduleProvider(y)).valueOrNull?.value,
  ];
});
