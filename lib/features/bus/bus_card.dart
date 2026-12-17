import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/now.dart';
import '../../core/cache/resource.dart';
import '../../data/bus/bus_board.dart';
import '../../data/bus/bus_card_model.dart';
import '../../data/bus/bus_models.dart';
import '../../data/bus/bus_repository.dart';
import 'bus_location.dart';

/// 홈 하단 버스 카드 — 학교 안까지 들어오는 시내버스 999번.
///
/// 가장 가까운 정류소 기준으로 다음 버스까지 남은 시간을 보여 준다. 학교 꼭대기
/// 회차지에서 버스가 쉬는 시간은 "휴식 중" 으로 드러낸다.
class BusCard extends ConsumerStatefulWidget {
  const BusCard({super.key});

  @override
  ConsumerState<BusCard> createState() => _BusCardState();
}

class _BusCardState extends ConsumerState<BusCard> {
  @override
  void initState() {
    super.initState();
    // 이미 허용돼 있을 때만 조용히 위치를 잡는다. 권한 창은 버튼을 눌러야 뜬다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(busLocationProvider.notifier).locateIfPermitted();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final res = ref.watch(busScheduleProvider).valueOrNull;
    // 갱신 실패·로딩 중에도 캐시가 있으면 그대로 보여 준다 (오프라인에서도 시간표는 동작).
    final schedule = res?.value;

    if (schedule == null) {
      if (res is ResourceError<BusSchedule>) {
        return _Frame(
          child: _Message(
            icon: Icons.cloud_off_outlined,
            text: '버스 시간표를 불러오지 못했어요',
            action: TextButton(
              onPressed: () => ref.invalidate(busScheduleProvider),
              child: const Text('다시 시도'),
            ),
          ),
        );
      }
      return const _Frame(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: LinearProgressIndicator(),
        ),
      );
    }

    final focus = ref.watch(busFocusProvider);
    if (focus == null) {
      return const _Frame(
        child: _Message(
          icon: Icons.directions_bus_outlined,
          text: '정류소 정보를 찾지 못했어요',
        ),
      );
    }

    final now = ref.watch(minuteTickProvider).valueOrNull ?? knutNow();
    final live = ref.watch(busLiveProvider(focus.key)).valueOrNull ?? const [];
    final model = buildBusCardModel(
      schedule: schedule,
      stopIds: focus.ids,
      now: now,
      events: ref.watch(busCalendarProvider),
      live: live,
    );

    return _Frame(
      trailing: _Actions(schedule: schedule),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _FocusLine(focus: focus),
          const SizedBox(height: 8),
          _Body(model: model, focus: focus, now: now),
          const _LocationHint(),
        ],
      ),
    );
  }
}

class _Frame extends StatelessWidget {
  const _Frame({required this.child, this.trailing});
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.directions_bus_rounded,
                  size: 20,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text('시내버스 999', style: theme.textTheme.titleSmall),
                const Spacer(),
                ?trailing,
              ],
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _Actions extends ConsumerWidget {
  const _Actions({required this.schedule});
  final BusSchedule schedule;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loc = ref.watch(busLocationProvider);
    final locating = loc.status == BusLocationStatus.locating;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: '내 위치에서 가까운 정류장',
          visualDensity: VisualDensity.compact,
          onPressed: locating
              ? null
              : () {
                  ref.read(busManualStopProvider.notifier).set(null);
                  ref.read(busLocationProvider.notifier).request();
                },
          icon: locating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  loc.hasFix ? Icons.my_location : Icons.location_searching,
                  size: 20,
                ),
        ),
        IconButton(
          tooltip: '정류장 직접 고르기',
          visualDensity: VisualDensity.compact,
          onPressed: () => _pickStop(context, ref, schedule),
          icon: const Icon(Icons.edit_location_alt_outlined, size: 20),
        ),
      ],
    );
  }

  Future<void> _pickStop(
    BuildContext context,
    WidgetRef ref,
    BusSchedule schedule,
  ) async {
    final stops = [...schedule.boardableStops]
      ..sort((a, b) {
        // 학교 정류소를 위로, 나머지는 이름순.
        final ca = a.name.contains('한국교통대') ? 0 : 1;
        final cb = b.name.contains('한국교통대') ? 0 : 1;
        return ca != cb ? ca - cb : a.name.compareTo(b.name);
      });
    final dirs = <String, Set<BusDirection>>{};
    for (final t in schedule.trips) {
      for (var i = 0; i < t.stops.length - 1; i++) {
        dirs.putIfAbsent(t.stops[i].stopId, () => {}).add(t.direction);
      }
    }
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        builder: (ctx, scroll) => ListView(
          controller: scroll,
          children: [
            ListTile(
              leading: const Icon(Icons.my_location),
              title: const Text('내 위치에서 자동으로'),
              onTap: () => Navigator.pop(ctx, ''),
            ),
            const Divider(height: 1),
            for (final s in stops)
              ListTile(
                title: Text(s.name),
                subtitle: Text(
                  [for (final d in dirs[s.id] ?? {}) d.label].join(' · '),
                ),
                onTap: () => Navigator.pop(ctx, s.id),
              ),
          ],
        ),
      ),
    );
    if (picked == null) return;
    ref
        .read(busManualStopProvider.notifier)
        .set(picked.isEmpty ? null : picked);
  }
}

class _FocusLine extends StatelessWidget {
  const _FocusLine({required this.focus});
  final BusFocus focus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final (icon, note) = switch (focus.source) {
      BusFocusSource.location => (
        Icons.place_outlined,
        '내 위치에서 약 ${_dist(focus.distance ?? 0)}',
      ),
      BusFocusSource.manual => (Icons.push_pin_outlined, '직접 고른 정류장'),
      BusFocusSource.fallback => (
        Icons.school_outlined,
        '기본 · 위치 버튼을 누르면 가까운 정류장으로',
      ),
    };
    final names = focus.stops.map((s) => s.name).join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: muted),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                names,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(left: 20),
          child: Text(
            note,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ],
    );
  }

  static String _dist(double m) => m < 1000
      ? '${(m / 10).round() * 10} m'
      : '${(m / 1000).toStringAsFixed(1)} km';
}

class _Body extends StatelessWidget {
  const _Body({required this.model, required this.focus, required this.now});
  final BusCardModel model;
  final BusFocus focus;
  final DateTime now;

  static const _wd = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    if (!model.isRunningToday) {
      final first = model.nextFirst;
      final day = model.nextDay;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Message(
            icon: Icons.do_not_disturb_on_outlined,
            text: model.closedReason != null
                ? '오늘은 운행하지 않아요 (${model.closedReason})'
                : '오늘 운행이 끝났어요',
          ),
          if (day != null && first != null)
            Padding(
              padding: const EdgeInsets.only(left: 28, top: 2),
              child: Text(
                '다음 운행 ${day.month}/${day.day}(${_wd[day.weekday - 1]}) '
                '첫차 ${_hm(first.scheduledMinutes)} · ${first.direction.label}',
                style: theme.textTheme.bodySmall?.copyWith(color: muted),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 28, top: 2),
            child: Text(
              '주말·공휴일·방학에는 운행하지 않아요',
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ),
        ],
      );
    }

    final nowM = now.hour * 60 + now.minute;
    return Column(
      children: [
        for (final b in model.boardings)
          _Row(boarding: b, nowMinutes: nowM, showStop: focus.stops.length > 1),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.boarding,
    required this.nowMinutes,
    required this.showStop,
  });
  final BusBoarding boarding;
  final int nowMinutes;
  final bool showStop;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final b = boarding;
    final remain = b.minutes - nowMinutes;
    final soon = b.arrivingNow || remain <= 1;

    final String sub;
    if (b.resting && b.layover != null) {
      sub =
          '회차지에서 휴식 중 · ${_hm(b.layover!.arriveMinutes)}~${_hm(b.layover!.departMinutes)}';
    } else if (b.isLive && b.delay.abs() >= 2) {
      sub =
          '실시간 · 시간표 ${_hm(b.scheduledMinutes)} (${b.delay > 0 ? '${b.delay}분 늦음' : '${-b.delay}분 빠름'})';
    } else if (b.isLive) {
      sub = '실시간';
    } else {
      sub = '시간표';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          SizedBox(
            width: 76,
            child: Text(
              soon ? '곧' : _remain(remain),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: soon ? scheme.error : scheme.primary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${_hm(b.minutes)} ${b.isLive && !b.resting ? '도착' : '출발'} · ${b.direction.label}',
                ),
                Row(
                  children: [
                    if (b.resting)
                      Padding(
                        padding: const EdgeInsets.only(right: 4),
                        child: Icon(
                          Icons.local_parking,
                          size: 14,
                          color: scheme.tertiary,
                        ),
                      ),
                    Flexible(
                      child: Text(
                        showStop ? '$sub · ${b.stop.name}' : sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: b.resting
                              ? scheme.tertiary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _remain(int min) {
    if (min < 60) return '$min분 후';
    final h = min ~/ 60;
    final m = min % 60;
    return m == 0 ? '$h시간 후' : '$h시간 $m분';
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});
  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: 20,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
        ?action,
      ],
    );
  }
}

/// 위치 권한·서비스 문제를 알리는 한 줄. 정상이면 아무것도 그리지 않는다.
class _LocationHint extends ConsumerWidget {
  const _LocationHint();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(busLocationProvider).status;
    final text = switch (status) {
      BusLocationStatus.denied => '위치 권한이 없어서 기본 정류장을 보여 드려요',
      BusLocationStatus.deniedForever => '위치 권한이 꺼져 있어요',
      BusLocationStatus.serviceOff => '기기의 위치 서비스가 꺼져 있어요',
      BusLocationStatus.failed => '현재 위치를 잡지 못했어요',
      _ => null,
    };
    if (text == null) return const SizedBox.shrink();
    final needsSettings =
        status == BusLocationStatus.deniedForever ||
        status == BusLocationStatus.serviceOff;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (needsSettings)
            TextButton(
              onPressed: () =>
                  ref.read(busLocationProvider.notifier).openSettings(),
              child: const Text('설정'),
            ),
        ],
      ),
    );
  }
}

String _hm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';
