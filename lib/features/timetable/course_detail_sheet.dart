import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';


import '../../data/attend/attend_repository.dart';
import '../../data/attend/attend_snapshot_repository.dart';
import '../../data/attend/attend_summary.dart';
import '../../data/semester/semester.dart';
import '../../data/timetable/course.dart';
import '../attend/attend_badge.dart';
import '../../core/demo/demo_snack.dart';

/// 강좌 상세 바텀시트 — 시간표 블록 / 수강과목 리스트에서 공통 사용.
Future<void> showCourseDetail(
  BuildContext context,
  Course course, {
  CourseAttendance? attendance,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _CourseDetailSheet(course: course, attendance: attendance),
  );
}

class _CourseDetailSheet extends ConsumerStatefulWidget {
  const _CourseDetailSheet({required this.course, this.attendance});
  final Course course;
  final CourseAttendance? attendance;

  @override
  ConsumerState<_CourseDetailSheet> createState() => _CourseDetailSheetState();
}

class _CourseDetailSheetState extends ConsumerState<_CourseDetailSheet> {
  CourseAttendance? _attend;
  bool _attendLoading = false;

  Course get course => widget.course;

  @override
  void initState() {
    super.initState();
    _attend =
        widget.attendance ??
        ref.read(attendSnapshotProvider).valueOrNull?[course.attendKey];
    if (_attend == null) _fetchAttendance();
  }

  Future<void> _fetchAttendance() async {
    setState(() => _attendLoading = true);
    try {
      final sem = await ref.read(currentSemesterProvider.future);
      final sessions = await ref
          .read(attendClientProvider)
          .sessionsFor(
            year: sem.year,
            hakgi: sem.hakgi,
            corsGb: course.corsGb,
            gwamokCd: course.gwamokCd,
            bunban: course.bunban.isEmpty ? '1' : course.bunban,
          )
          .timeout(const Duration(seconds: 15));
      final a = CourseAttendance.fromSessions(sessions);
      if (a.courseKey.isNotEmpty) {
        await ref.read(attendSnapshotRepositoryProvider).upsert(a);
      }
      if (mounted) setState(() => _attend = a);
    } catch (e) {
      if (kDebugMode) debugPrint('[courseDetail] 출결 조회 실패: $e');
    } finally {
      if (mounted) setState(() => _attendLoading = false);
    }
  }

  /// 원래 앱은 학교 리포트 서버에서 강의계획서 PDF 를 받아 열었다.
  Future<void> _openSyllabus() async => showDemoUnsupported(context, '강의계획서');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(course.gwamokNm, style: theme.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            [
              if (course.isuNm.isNotEmpty) course.isuNm,
              '${course.credits}학점',
              if (course.deptNm.isNotEmpty) course.deptNm,
              if (course.retake) '재수강',
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),

          _row(Icons.schedule, course.rawTime),
          _row(Icons.location_on_outlined, course.room),
          _row(Icons.person_outline, course.professor),
          if (course.totInwon > 0)
            _row(Icons.groups_outlined, '수강인원 ${course.totInwon}명'),

          const SizedBox(height: 12),
          _AttendSection(a: _attend, loading: _attendLoading),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _openSyllabus,
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('강의계획서'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: null, // TODO: 캠퍼스 지도 + 피난안내도 (app-plan §8.6)
                  icon: const Icon(Icons.map_outlined, size: 18),
                  label: const Text('강의실 위치'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '강의실 지도는 준비 중입니다.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),

          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () {
              Navigator.pop(context);
              context.push('/attend?gwamok=${course.gwamokCd}');
            },
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(46),
            ),
            icon: const Icon(Icons.how_to_reg_outlined),
            label: const Text('이 수업 출결하기'),
          ),
        ],
      ),
    );
  }

  Widget _row(IconData i, String t) {
    if (t.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(i, size: 16),
          const SizedBox(width: 8),
          Expanded(child: Text(t)),
        ],
      ),
    );
  }
}

/// 전체 출결 섹션 — 항상 표시. 라벨 + 슬림 상황바(회차별 색 조각). 탭 → 상세 팝업.
class _AttendSection extends StatelessWidget {
  const _AttendSection({required this.a, required this.loading});
  final CourseAttendance? a;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    final hasData = a != null && a!.marks.isNotEmpty;
    final bar = hasData
        ? AttendStrip(marks: a!.marks, height: 8)
        : _placeholderBar(scheme);

    return InkWell(
      onTap: hasData
          ? () => showDialog<void>(
              context: context,
              builder: (_) => _AttendDetailDialog(a: a!),
            )
          : null,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.event_available_outlined,
                  size: 14,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text('출결', style: Theme.of(context).textTheme.labelMedium),
                const SizedBox(width: 6),
                if (hasData)
                  Text(
                    '결석 ${a!.absenceEquiv}/${a!.limit}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: attendColor(a!.level, scheme),
                    ),
                  )
                else
                  Text(
                    loading ? '불러오는 중…' : '출결 정보 없음',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                const Spacer(),
                if (hasData && a!.hasIssue)
                  Icon(
                    attendIcon(a!.level),
                    size: 15,
                    color: attendColor(a!.level, scheme),
                  ),
                if (hasData)
                  Icon(
                    Icons.chevron_right,
                    size: 16,
                    color: scheme.onSurfaceVariant,
                  ),
              ],
            ),
            const SizedBox(height: 5),
            bar,
          ],
        ),
      ),
    );
  }

  Widget _placeholderBar(ColorScheme s) => Container(
    height: 8,
    decoration: BoxDecoration(
      color: s.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(4),
    ),
  );
}

class _AttendDetailDialog extends StatelessWidget {
  const _AttendDetailDialog({required this.a});
  final CourseAttendance a;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = attendColor(a.level, scheme);
    final remain = a.limit - a.absenceEquiv;
    final upcoming = a.marks.where((m) => !m.isPast).toList();
    final past = a.marks.where((m) => m.isPast).toList().reversed.toList();

    return AlertDialog(
      title: const Text('출결 현황'),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AttendStrip(marks: a.marks, height: 12),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 4,
              children: [
                for (final st in AttendStatus.values) _legend(context, st),
              ],
            ),
            const SizedBox(height: 12),

            // 결석 요약
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  _line('결석 환산', '${a.absenceEquiv}회', bold: true),
                  _line('결석 한도', '${a.limit}회 (총 ${a.planned}회의 1/4)'),
                  _line(
                    remain >= 0 ? '남은 여유' : '한도 초과',
                    '${remain.abs()}회',
                    bold: true,
                    color: color,
                  ),
                  if (a.late > 0)
                    _line('지각', '${a.late}회 (3회 = 결석 1회)', dim: true),
                  if (a.excused > 0)
                    _line('인정결석', '${a.excused}회 (한도 제외)', dim: true),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 회차별 목록
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final m in past) _sessionRow(context, m),
                  if (upcoming.isNotEmpty) ...[
                    const Padding(
                      padding: EdgeInsets.fromLTRB(0, 8, 0, 4),
                      child: Text('예정', style: TextStyle(fontSize: 11)),
                    ),
                    for (final m in upcoming) _sessionRow(context, m),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('확인'),
        ),
      ],
    );
  }

  Widget _legend(BuildContext context, AttendStatus st) {
    final c = statusColor(st, Theme.of(context).colorScheme);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 3),
        Text(statusLabel(st), style: const TextStyle(fontSize: 11)),
      ],
    );
  }

  Widget _sessionRow(BuildContext context, SessionMark m) {
    final scheme = Theme.of(context).colorScheme;
    final d = m.d;
    final dateStr = d == null ? m.date : '${d.month}/${d.day}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: statusColor(m.status, scheme),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 44,
            child: Text(dateStr, style: const TextStyle(fontSize: 12)),
          ),
          Text(
            m.raw.isEmpty ? '미입력' : m.raw,
            style: TextStyle(
              fontSize: 12,
              color: m.status == AttendStatus.pending
                  ? scheme.onSurfaceVariant
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(
    String k,
    String v, {
    bool bold = false,
    bool dim = false,
    Color? color,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(k, style: TextStyle(fontSize: dim ? 12 : 14)),
        Text(
          v,
          style: TextStyle(
            fontSize: dim ? 12 : 14,
            fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
            color: color,
          ),
        ),
      ],
    ),
  );
}
