import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../common/stale_banner.dart';
import '../../core/cache/resource.dart';
import '../../data/library/seat_models.dart';
import '../../data/library/seat_repository.dart';

/// 열람실 좌석현황 — 열람실 목록. 도서관 탭의 잔여석 카드에서 들어온다.
///
/// 도서관 전체에서 유일하게 스크래핑이 아닌 JSON API 이고 로그인도 필요 없다
///.
class SeatRoomsPage extends ConsumerWidget {
  const SeatRoomsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(seatStatusProvider);
    final res = async.valueOrNull ?? const ResourceLoading<SeatStatus>();

    return Scaffold(
      appBar: AppBar(title: const Text('열람실 좌석')),
      body: RefreshIndicator(
        // `refresh()` 만 부르면 DB 캐시만 바뀌고 **화면은 그대로**다.
        // provider 의 스트림은 첫 조회 뒤 끝나 있어서 다시 emit 하지 않는다
        // (앱을 다시 켜야 새 값이 보였다). 다른 화면들처럼 invalidate 까지 해야 한다.
        onRefresh: () async {
          await ref.read(seatRepositoryProvider).refresh();
          ref.invalidate(seatStatusProvider);
        },
        child: Column(
          children: [
            StaleBanner(
              updatedAt: res.updatedAt,
              isStale: res is ResourceData<SeatStatus> && res.isStale,
              changed: res is ResourceData<SeatStatus> && res.changed,
              // 좌석 서버는 운영시간 외 차단이 정상 동작이라 배너로 떠들지 않는다.
              error: null,
            ),
            Expanded(
              child: res.map(
                loading: (v) => v == null
                    ? const Center(child: CircularProgressIndicator())
                    : _Body(status: v),
                data: (v, _, _, _) => _Body(status: v),
                error: (e, v, _) =>
                    v != null ? _Body(status: v) : _Unavailable(error: e),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.status});
  final SeatStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (status.rooms.isEmpty)
          Text(
            '열려 있는 열람실이 없습니다.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          for (final r in status.rooms) _RoomTile(room: r),
        const SizedBox(height: 20),
        const _Note(
          '좌석 예약·발권은 열람실 입구의 좌석배정기에서 합니다. '
          '시험기간과 그 전 1주는 24시간 운영하고, 운영시간 밖에는 현황 조회도 막힙니다.',
        ),
      ],
    );
  }
}

class _RoomTile extends StatelessWidget {
  const _RoomTile({required this.room});
  final SeatRoom room;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final full = room.remainCount == 0;
    final color = full
        ? theme.colorScheme.error
        : room.usageRate > 0.8
        ? Colors.orange
        : theme.colorScheme.primary;
    final wait = room.waitCount > 0 ? ' · 대기 ${room.waitCount}명' : '';

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/library/seats/${room.roomNo}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(room.name, style: theme.textTheme.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      '${room.floorName} · '
                      '${fmtHhmm(room.openTime)}~${fmtHhmm(room.closeTime)}$wait',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(3),
                      child: LinearProgressIndicator(
                        value: room.usageRate.clamp(0.0, 1.0),
                        minHeight: 5,
                        color: color,
                        backgroundColor:
                            theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    full ? '만석' : '${room.remainCount}석',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  Text(
                    '전체 ${room.totalCount}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const Icon(Icons.chevron_right, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

/// 좌석 서버에 못 닿은 상태. 운영시간 외 차단이 정상 동작이라 "오류"로
/// 몰아붙이지 않는다.
class _Unavailable extends StatelessWidget {
  const _Unavailable({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 80, 32, 32),
      children: [
        Icon(
          Icons.chair_outlined,
          size: 56,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 18),
        Text(
          '좌석 현황을 지금은 볼 수 없습니다',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          '열람실 운영시간 밖에는 좌석 서버 접속이 막힙니다. '
          '교내망에서만 열리는 시간대도 있습니다.\n당겨서 다시 시도해 보세요.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          '$error',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}
