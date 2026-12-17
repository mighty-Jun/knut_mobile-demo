import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/resource.dart';
import '../../data/library/seat_models.dart';
import '../../data/library/seat_repository.dart';

/// 열람실 하나의 좌석 배치도.
///
/// 칸 색은 앱이 정하지 않는다 — 서버가 `/api/seat/types` 로 좌석 종류별
/// 배경색(`seat_color`)과 글자색(`base_color`)을 준다. 원본 전광판과 같은 색이어야
/// 실제 열람실에서 눈으로 대조가 된다.
///
/// 그리기는 위젯이 아니라 [CustomPaint] 한 장이다. 제1열람실이 34×16 = 544칸이라
/// 칸마다 위젯을 두면(처음엔 `Tooltip` 까지 달았다) 화면이 눈에 띄게 굼떴다.
class SeatMapPage extends ConsumerStatefulWidget {
  const SeatMapPage({super.key, required this.roomNo});

  final int roomNo;

  @override
  ConsumerState<SeatMapPage> createState() => _SeatMapPageState();
}

class _SeatMapPageState extends ConsumerState<SeatMapPage> {
  Seat? _selected;

  @override
  Widget build(BuildContext context) {
    final status =
        (ref.watch(seatStatusProvider).valueOrNull ??
                const ResourceLoading<SeatStatus>())
            .value;
    final seatsRes =
        ref.watch(roomSeatsProvider(widget.roomNo)).valueOrNull ??
        const ResourceLoading<RoomSeats>();
    final room = status?.roomOf(widget.roomNo);

    return Scaffold(
      appBar: AppBar(title: Text(room?.name ?? '좌석 배치도')),
      body: RefreshIndicator(
        // 캐시만 갱신하면 화면이 안 바뀐다 — invalidate 까지 해야 다시 구독된다.
        onRefresh: () async {
          await ref.read(seatRepositoryProvider).refreshSeats(widget.roomNo);
          await ref.read(seatRepositoryProvider).refresh();
          ref.invalidate(roomSeatsProvider(widget.roomNo));
          ref.invalidate(seatStatusProvider);
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            if (room != null) ...[
              _Summary(room: room),
              const SizedBox(height: 12),
            ],
            if (status != null) ...[
              _Legend(types: status.types),
              const SizedBox(height: 12),
            ],
            seatsRes.map(
              loading: (v) => v == null
                  ? const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : _map(room, v, status),
              data: (v, _, _, _) => _map(room, v, status),
              error: (e, v, _) => v != null
                  ? _map(room, v, status)
                  : _Failed(error: e),
            ),
            const SizedBox(height: 16),
            Text(
              '좌석 예약·발권은 열람실 입구의 좌석배정기에서만 됩니다. '
              '이 화면은 현황만 보여 줍니다.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _map(SeatRoom? room, RoomSeats data, SeatStatus? status) {
    if (room == null) {
      return const _Failed(error: '열람실 정보를 찾지 못했습니다.');
    }
    if (room.cols <= 0 || room.rows <= 0 || data.seats.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 40),
        child: Text(
          '이 열람실은 좌석 배치도가 제공되지 않습니다.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SelectedBar(seat: _selected, types: status?.typeByGubun ?? const {}),
        if (_selected == null) _SoonestFree(seats: data),
        const SizedBox(height: 6),
        _SeatMap(
          room: room,
          seats: data.seats,
          types: status?.typeByGubun ?? const {},
          selected: _selected,
          onTap: (s) => setState(() => _selected = s),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.room});
  final SeatRoom room;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      children: [
        Text(
          '${room.remainCount}',
          style: theme.textTheme.headlineMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: room.remainCount == 0
                ? theme.colorScheme.error
                : theme.colorScheme.primary,
          ),
        ),
        const SizedBox(width: 6),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            '/ ${room.totalCount}석 남음',
            style: theme.textTheme.bodyMedium,
          ),
        ),
        const Spacer(),
        Text(
          '${fmtHhmm(room.openTime)} ~ ${fmtHhmm(room.closeTime)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.types});
  final List<SeatType> types;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final t in types)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 13,
                height: 13,
                decoration: BoxDecoration(
                  color: Color(parseHexColor(t.seatColor) ?? 0xFF9E9E9E),
                  borderRadius: BorderRadius.circular(3),
                  border: Border.all(
                    color: Theme.of(context).dividerColor,
                    width: 0.5,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              Text(t.name, style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
      ],
    );
  }
}

/// 고른 좌석을 글자로 알려 준다. 칸이 작아 번호가 안 보일 때가 있어서,
/// 번호는 여기서 읽는 것을 기본으로 삼는다.
class _SelectedBar extends StatelessWidget {
  const _SelectedBar({required this.seat, required this.types});

  final Seat? seat;
  final Map<int, SeatType> types;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = seat;
    if (s == null) {
      return Text(
        '좌석을 누르면 번호와 상태가 여기 나옵니다.',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }
    final t = types[s.typeKey];
    return Row(
      children: [
        Container(
          width: 13,
          height: 13,
          decoration: BoxDecoration(
            color: Color(parseHexColor(t?.seatColor ?? '') ?? 0xFF9E9E9E),
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 7),
        Text(
          '${s.name}번',
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          t?.name ?? (s.inUse ? '이용중' : '이용가능'),
          style: theme.textTheme.bodyMedium,
        ),
        if (s.returnAt != null) ...[
          const Spacer(),
          Text(
            '${fmtClock(s.returnAt!)}까지 · ${fmtRemain(s.returnAt!)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

/// 가장 먼저 비는 자리 한 줄. 만석에 가까울 때 제일 쓸모 있다.
class _SoonestFree extends StatelessWidget {
  const _SoonestFree({required this.seats});
  final RoomSeats seats;

  @override
  Widget build(BuildContext context) {
    final s = seats.soonestFree;
    if (s == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        '가장 먼저 비는 자리 ${s.name}번 · '
        '${fmtClock(s.returnAt!)} (${fmtRemain(s.returnAt!)})',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// 좌표 그리드. `y_pos` 가 행, `x_pos` 가 열이고 **둘 다 1-based**,
/// 좌석이 없는 칸은 비워 둔다.
///
/// 높이를 반드시 [SizedBox] 로 묶어 둔다. 예전에 `constrained: false` 인
/// [InteractiveViewer] 를 `ListView` 안에 그냥 뒀다가 높이가 무한대로 잡혀
/// 배치도가 통째로 안 보였다(릴리즈 빌드라 assert 도 안 떴다).
class _SeatMap extends StatelessWidget {
  const _SeatMap({
    required this.room,
    required this.seats,
    required this.types,
    required this.selected,
    required this.onTap,
  });

  final SeatRoom room;
  final List<Seat> seats;
  final Map<int, SeatType> types;
  final Seat? selected;
  final ValueChanged<Seat> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        // 칸은 정사각으로 둔다. 가로에 맞춰 늘리기만 하면 캐럴실(3열×14행)처럼
        // 좁고 긴 방에서 좌석이 납작한 띠가 된다. 가로·세로 중 빡빡한 쪽에 맞춘다.
        const maxHeight = 460.0;
        final cell = math.min(width / room.cols, maxHeight / room.rows);
        final canvasW = cell * room.cols;
        final canvasH = cell * room.rows;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: theme.dividerColor),
                borderRadius: BorderRadius.circular(8),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: width,
                  height: canvasH,
                  child: InteractiveViewer(
                    maxScale: 6,
                    // 좁은 방은 가운데로 모은다.
                    child: Center(
                      child: SizedBox(
                        width: canvasW,
                        height: canvasH,
                        child: _SeatCanvas(
                          room: room,
                          seats: seats,
                          types: types,
                          selected: selected,
                          onTap: onTap,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '손가락 두 개로 확대하면 좌석 번호가 보입니다.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _SeatCanvas extends StatefulWidget {
  const _SeatCanvas({
    required this.room,
    required this.seats,
    required this.types,
    required this.selected,
    required this.onTap,
  });

  final SeatRoom room;
  final List<Seat> seats;
  final Map<int, SeatType> types;
  final Seat? selected;
  final ValueChanged<Seat> onTap;

  @override
  State<_SeatCanvas> createState() => _SeatCanvasState();
}

class _SeatCanvasState extends State<_SeatCanvas> {
  Size _size = Size.zero;

  void _handleTap(TapUpDetails d) {
    if (_size == Size.zero) return;
    final cw = _size.width / widget.room.cols;
    final ch = _size.height / widget.room.rows;
    final x = (d.localPosition.dx / cw).floor() + 1;
    final y = (d.localPosition.dy / ch).floor() + 1;
    for (final s in widget.seats) {
      if (s.x == x && s.y == y) {
        widget.onTap(s);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapUp: _handleTap,
      child: LayoutBuilder(
        builder: (context, constraints) {
          _size = Size(constraints.maxWidth, constraints.maxHeight);
          return CustomPaint(
            size: _size,
            painter: _SeatPainter(
              room: widget.room,
              seats: widget.seats,
              types: widget.types,
              selected: widget.selected,
              textColor: Theme.of(context).colorScheme.onSurface,
            ),
          );
        },
      ),
    );
  }
}

class _SeatPainter extends CustomPainter {
  _SeatPainter({
    required this.room,
    required this.seats,
    required this.types,
    required this.selected,
    required this.textColor,
  });

  final SeatRoom room;
  final List<Seat> seats;
  final Map<int, SeatType> types;
  final Seat? selected;
  final Color textColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cw = size.width / room.cols;
    final ch = size.height / room.rows;
    final pad = (cw * 0.08).clamp(0.5, 2.0);
    final paint = Paint()..style = PaintingStyle.fill;
    // 칸이 이만큼은 돼야 번호가 읽힌다. 그 아래면 색만 칠한다.
    final showNumbers = cw >= 14 && ch >= 14;

    for (final s in seats) {
      final t = types[s.typeKey];
      final rect = Rect.fromLTWH(
        (s.x - 1) * cw + pad,
        (s.y - 1) * ch + pad,
        cw - pad * 2,
        ch - pad * 2,
      );
      paint.color = Color(
        parseHexColor(t?.seatColor ?? '') ?? 0xFF82D5BE,
      );
      final rrect = RRect.fromRectAndRadius(
        rect,
        Radius.circular((cw * 0.15).clamp(1.0, 4.0)),
      );
      canvas.drawRRect(rrect, paint);

      if (identical(s, selected) ||
          (selected != null &&
              selected!.roomNo == s.roomNo &&
              selected!.number == s.number)) {
        canvas.drawRRect(
          rrect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = textColor,
        );
      }

      if (showNumbers && s.name.isNotEmpty) {
        final tp = TextPainter(
          text: TextSpan(
            text: s.name,
            style: TextStyle(
              color: Color(parseHexColor(t?.baseColor ?? '') ?? 0xFFFFFFFF),
              fontSize: (ch * 0.42).clamp(6.0, 13.0),
              fontWeight: FontWeight.w600,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout(maxWidth: rect.width);
        if (tp.width <= rect.width) {
          tp.paint(
            canvas,
            Offset(
              rect.left + (rect.width - tp.width) / 2,
              rect.top + (rect.height - tp.height) / 2,
            ),
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_SeatPainter old) =>
      old.seats != seats ||
      old.selected != selected ||
      old.types != types ||
      old.textColor != textColor;
}

class _Failed extends StatelessWidget {
  const _Failed({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          Icon(
            Icons.chair_outlined,
            size: 44,
            color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 12),
          Text('좌석 배치를 불러오지 못했습니다', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(
            '$error',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
