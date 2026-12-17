import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/now.dart';
import '../../data/attend/attend_summary.dart';
import '../../data/timetable/course.dart';
import '../attend/attend_badge.dart';

/// 주간 시간표 그리드. 요일(월~) × 시간.
///
/// 현재 시각 줄은 [_NowLine] 이 따로 맡는다 — 1분 틱이 그리드·과목 목록까지
/// 다시 그리지 않도록 틱 구독을 그 줄 하나로 가둬 둔다.
class WeekGrid extends StatelessWidget {
  const WeekGrid({
    super.key,
    required this.blocks,
    this.onTap,
    this.highlightNow = true,
    this.absences = const {},
  });

  final List<TimetableBlock> blocks;
  final void Function(TimetableBlock)? onTap;
  final bool highlightNow;

  /// 강좌키(`CORS_GB|BUNBAN|GWAMOK_CD`) → 출결 요약.
  final Map<String, CourseAttendance> absences;

  static const _dayNames = ['월', '화', '수', '목', '금', '토', '일'];
  static const _pxPerMin = 1.05;
  static const _timeColW = 40.0;
  static const _headerH = 28.0;

  @override
  Widget build(BuildContext context) {
    if (blocks.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('이번 학기 시간표가 없습니다'),
        ),
      );
    }

    final maxDay = blocks.map((b) => b.weekday).reduce((a, b) => a > b ? a : b);
    final dayCount = maxDay.clamp(5, 7);
    final startMin = blocks
        .map((b) => b.startMinutes)
        .reduce((a, b) => a < b ? a : b);
    final endMin = blocks
        .map((b) => b.endMinutes)
        .reduce((a, b) => a > b ? a : b);
    final gridStart = (startMin ~/ 60) * 60;
    final gridEnd = ((endMin + 59) ~/ 60) * 60;
    final gridH = (gridEnd - gridStart) * _pxPerMin;

    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, c) {
        final colW = (c.maxWidth - _timeColW) / dayCount;
        return SingleChildScrollView(
          child: SizedBox(
            height: _headerH + gridH,
            child: Stack(
              children: [
                // 요일 헤더
                for (var d = 0; d < dayCount; d++)
                  Positioned(
                    left: _timeColW + d * colW,
                    top: 0,
                    width: colW,
                    height: _headerH,
                    child: Center(
                      child: Text(
                        _dayNames[d],
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                // 시간 눈금
                for (var m = gridStart; m <= gridEnd; m += 60)
                  Positioned(
                    left: 0,
                    top: _headerH + (m - gridStart) * _pxPerMin - 6,
                    width: _timeColW,
                    child: Text(
                      '${m ~/ 60}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                for (var m = gridStart; m <= gridEnd; m += 60)
                  Positioned(
                    left: _timeColW,
                    right: 0,
                    top: _headerH + (m - gridStart) * _pxPerMin,
                    child: Divider(height: 1, color: scheme.outlineVariant),
                  ),
                // 현재 시각 라인 (1분 틱은 이 안에만 갇혀 있다)
                if (highlightNow)
                  Positioned(
                    left: _timeColW,
                    right: 0,
                    top: _headerH,
                    height: gridH,
                    child: IgnorePointer(
                      child: _NowLine(
                        gridStart: gridStart,
                        gridEnd: gridEnd,
                        dayCount: dayCount,
                        colW: colW,
                        color: scheme.error,
                      ),
                    ),
                  ),
                // 수업 블록
                for (final b in blocks)
                  if (b.weekday <= dayCount)
                    Positioned(
                      left: _timeColW + (b.weekday - 1) * colW + 1,
                      width: colW - 2,
                      top: _headerH + (b.startMinutes - gridStart) * _pxPerMin,
                      height: (b.endMinutes - b.startMinutes) * _pxPerMin - 2,
                      child: _BlockCard(
                        block: b,
                        onTap: onTap,
                        attend: absences[b.course.attendKey],
                      ),
                    ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// 현재 시각을 가리키는 가로줄. 1분마다 다시 그려지는 건 이 위젯뿐이다
/// (탭을 다시 열 때도 [minuteTickProvider] 의 최신 값으로 그려진다).
class _NowLine extends ConsumerWidget {
  const _NowLine({
    required this.gridStart,
    required this.gridEnd,
    required this.dayCount,
    required this.colW,
    required this.color,
  });

  final int gridStart;
  final int gridEnd;
  final int dayCount;
  final double colW;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(minuteTickProvider).valueOrNull ?? knutNow();
    final nowMin = now.hour * 60 + now.minute;
    if (nowMin < gridStart || nowMin > gridEnd || now.weekday > dayCount) {
      return const SizedBox.shrink();
    }
    return CustomPaint(
      size: Size.infinite,
      painter: _NowLinePainter(
        dx: (now.weekday - 1) * colW,
        dy: (nowMin - gridStart) * WeekGrid._pxPerMin,
        width: colW,
        color: color,
      ),
    );
  }
}

class _NowLinePainter extends CustomPainter {
  const _NowLinePainter({
    required this.dx,
    required this.dy,
    required this.width,
    required this.color,
  });

  final double dx;
  final double dy;
  final double width;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Rect.fromLTWH(dx, dy, width, 2), Paint()..color = color);

  @override
  bool shouldRepaint(_NowLinePainter old) =>
      old.dx != dx || old.dy != dy || old.width != width || old.color != color;
}

class _BlockCard extends StatelessWidget {
  const _BlockCard({required this.block, this.onTap, this.attend});
  final TimetableBlock block;
  final void Function(TimetableBlock)? onTap;
  final CourseAttendance? attend;

  @override
  Widget build(BuildContext context) {
    final bg = _palette[block.course.gwamokCd.hashCode.abs() % _palette.length];
    final fg = bg.computeLuminance() > 0.5 ? Colors.black87 : Colors.white;
    final issue = attend?.hasIssue ?? false;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap == null ? null : () => onTap!(block),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      block.course.gwamokNm,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        color: fg,
                      ),
                    ),
                  ),
                  if (issue)
                    Icon(
                      attendIcon(attend!.level),
                      size: 13,
                      color: attend!.level == AttendLevel.over
                          ? Colors.white
                          : const Color(0xFFFFE08A),
                    ),
                ],
              ),
              if (_roomShort(block.course.room).isNotEmpty)
                Text(
                  _roomShort(block.course.room),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    color: fg.withValues(alpha: 0.85),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// "공학관 (225)" → "225" / "W18-113" → "W18-113"
  static String _roomShort(String room) {
    final paren = RegExp(r'\(([^)]+)\)').firstMatch(room);
    if (paren != null) return paren.group(1)!.trim();
    return room.trim();
  }

  static const _palette = [
    Color(0xFF5B8DEF),
    Color(0xFF57B894),
    Color(0xFFE8863C),
    Color(0xFF9B72CF),
    Color(0xFFD9556B),
    Color(0xFF3FA7B5),
    Color(0xFFC9A227),
  ];
}
