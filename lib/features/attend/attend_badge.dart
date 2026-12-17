import 'package:flutter/material.dart';

import '../../data/attend/attend_summary.dart';

Color attendColor(AttendLevel level, ColorScheme s) => switch (level) {
  AttendLevel.over => s.error,
  AttendLevel.warn => const Color(0xFFE8863C),
  AttendLevel.ok => s.onSurfaceVariant,
};

IconData attendIcon(AttendLevel level) => switch (level) {
  AttendLevel.over => Icons.cancel,
  AttendLevel.warn => Icons.warning_amber_rounded,
  AttendLevel.ok => Icons.check_circle_outline,
};

Color statusColor(AttendStatus st, ColorScheme s) => switch (st) {
  AttendStatus.present => s.primary,
  AttendStatus.late => const Color(0xFFE8863C),
  AttendStatus.absent => s.error,
  AttendStatus.excused => const Color(0xFF3FA7B5),
  AttendStatus.pending => s.surfaceContainerHighest,
};

String statusLabel(AttendStatus st) => switch (st) {
  AttendStatus.present => '출석',
  AttendStatus.late => '지각',
  AttendStatus.absent => '결석',
  AttendStatus.excused => '인정',
  AttendStatus.pending => '미입력',
};

/// 회차별 출결을 조각조각 이어붙인 슬림 바.
class AttendStrip extends StatelessWidget {
  const AttendStrip({super.key, required this.marks, this.height = 7});

  final List<SessionMark> marks;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (marks.isEmpty) {
      return SizedBox(height: height);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < marks.length; i++) ...[
              if (i > 0) const SizedBox(width: 1),
              Expanded(
                child: ColoredBox(color: statusColor(marks[i].status, scheme)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 결석 경고 뱃지 (문제 없으면 안 그림). 리스트/블록용 아이콘.
class AttendBadge extends StatelessWidget {
  const AttendBadge(this.attendance, {super.key});
  final CourseAttendance? attendance;

  @override
  Widget build(BuildContext context) {
    final a = attendance;
    if (a == null || !a.hasIssue) return const SizedBox.shrink();
    final color = attendColor(a.level, Theme.of(context).colorScheme);
    return Icon(attendIcon(a.level), size: 15, color: color);
  }
}
