import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/cache_providers.dart';
import '../../core/cache/resource.dart';
import '../../core/cache/swr.dart';
import '../../core/demo/demo_errors.dart';
import '../../core/demo/demo_library.dart';
import 'seat_models.dart';

/// 열람실 좌석 현황. 데모판은 [demoSeatStatus]·[demoRoomSeats] 의 예시 배치를 쓴다.
class SeatClient {
  SeatClient();

  /// 열람실 목록 + 상태색. 도서관 탭 첫 화면이 쓰는 가벼운 쪽.
  Future<SeatStatus> fetchStatus() => demoDelay(demoSeatStatus());

  /// 열람실 하나의 좌석 배치.
  Future<RoomSeats> fetchSeats(int roomNo) => demoDelay(demoRoomSeats(roomNo));
}

/// 좌석 서버에 닿지 못했을 때. 운영시간 외 차단이 흔한 원인이라 UI 가 이를
/// "오류"가 아니라 "지금은 볼 수 없음"으로 다룬다.
class SeatUnavailable implements Exception {
  const SeatUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 좌석 현황. 실시간 값이라 soft TTL 0 (`Freshness.txn`) — 캐시를 즉시 보여
/// 주되 항상 뒤에서 다시 받는다.
class SeatRepository {
  SeatRepository(this._ref);
  final Ref _ref;

  Stream<Resource<SeatStatus>> watch({bool force = false}) {
    final db = _ref.read(appDbProvider);
    final client = _ref.read(seatClientProvider);
    return swr<SeatStatus>(
      db: db,
      key: 'library/seat',
      freshness: Freshness.txn,
      forceRefresh: force,
      fetch: client.fetchStatus,
      encode: (s) => s.toJson(),
      decode: (j) => SeatStatus.fromJson((j as Map).cast<String, dynamic>()),
    );
  }

  Future<void> refresh() => watch(force: true).drain<void>();

  /// 열람실 하나의 좌석 배치. 지도 화면을 열 때만 받는다.
  Stream<Resource<RoomSeats>> watchSeats(int roomNo, {bool force = false}) {
    final db = _ref.read(appDbProvider);
    final client = _ref.read(seatClientProvider);
    return swr<RoomSeats>(
      db: db,
      key: 'library/seat/room/$roomNo',
      freshness: Freshness.txn,
      forceRefresh: force,
      fetch: () => client.fetchSeats(roomNo),
      encode: (s) => s.toJson(),
      decode: (j) => RoomSeats.fromJson((j as Map).cast<String, dynamic>()),
    );
  }

  Future<void> refreshSeats(int roomNo) =>
      watchSeats(roomNo, force: true).drain<void>();
}

final seatClientProvider = Provider<SeatClient>((_) => SeatClient());

final seatRepositoryProvider = Provider<SeatRepository>(SeatRepository.new);

/// 좌석 현황 스트림.
final seatStatusProvider = StreamProvider<Resource<SeatStatus>>((ref) async* {
  yield* ref.watch(seatRepositoryProvider).watch();
});

/// 열람실별 좌석 배치. 지도 화면에서만 구독된다.
final roomSeatsProvider =
    StreamProvider.family<Resource<RoomSeats>, int>((ref, roomNo) async* {
      yield* ref.watch(seatRepositoryProvider).watchSeats(roomNo);
    });
