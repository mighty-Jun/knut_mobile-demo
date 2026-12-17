import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/stale_banner.dart';
import '../../core/cache/resource.dart';
import '../../data/attend/attend_snapshot_repository.dart';
import '../../data/attend/attend_summary.dart';
import '../../data/semester/semester.dart';
import '../../data/timetable/course.dart';
import '../../data/timetable/timetable_repository.dart';
import '../attend/attend_badge.dart';
import '../shell/app_shell.dart';
import 'course_detail_sheet.dart';
import 'week_grid.dart';

class TimetablePage extends ConsumerStatefulWidget {
  const TimetablePage({super.key});

  @override
  ConsumerState<TimetablePage> createState() => _TimetablePageState();
}

class _TimetablePageState extends ConsumerState<TimetablePage> {
  /// null = 현재 학기(위 `currentSemesterProvider`). 값이 있으면 그 학기를 본다.
  Semester? _viewing;

  Future<void> _pickSemester(Semester current) async {
    final picked = await showModalBottomSheet<Semester?>(
      context: context,
      isScrollControlled: true,
      builder: (context) =>
          _SemesterPickerSheet(current: current, initial: _viewing ?? current),
    );
    if (!mounted) return;
    // `picked == current` 도 "현재 학기로" 취급 — 항상 최신을 따라가게 override 를 지운다.
    setState(() => _viewing = (picked == null || picked == current) ? null : picked);
  }

  @override
  Widget build(BuildContext context) {
    final semAsync = ref.watch(currentSemesterProvider);
    final current = semAsync.valueOrNull;
    final sem = _viewing ?? current;
    final viewingOther = _viewing != null;

    final res = sem == null
        ? const ResourceLoading<List<TimetableBlock>>()
        : viewingOther
        ? ref.watch(timetableBlocksForSemesterProvider(sem))
        : ref.watch(timetableBlocksProvider);
    final courses = sem == null
        ? null
        : viewingOther
        ? ref.watch(coursesForSemesterProvider(sem)).valueOrNull?.value
        : ref.watch(coursesProvider).valueOrNull?.value;
    final absences =
        ref.watch(attendSnapshotProvider).valueOrNull ??
        const <String, CourseAttendance>{};

    return Scaffold(
      appBar: KnutAppBar(
        title: '시간표',
        actions: [
          if (sem != null)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 4),
                child: TextButton.icon(
                  // `current` 가 아직 안 왔으면(드묾) 지금 보이는 학기를 기준으로 연다.
                  onPressed: () => _pickSemester(current ?? sem),
                  icon: const Icon(Icons.expand_more, size: 18),
                  label: Text(sem.label),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          if (viewingOther) {
            await ref.read(timetableRepositoryProvider).refresh(sem!);
            ref.invalidate(coursesForSemesterProvider(sem));
          } else {
            final s = await ref.read(currentSemesterProvider.future);
            await ref.read(timetableRepositoryProvider).refresh(s);
            ref.invalidate(coursesProvider);
          }
        },
        child: Column(
          children: [
            if (viewingOther)
              _OtherSemesterBanner(
                semester: sem!,
                onReset: () => setState(() => _viewing = null),
              )
            else
              StaleBanner(
                updatedAt: res.updatedAt,
                isStale:
                    res is ResourceData<List<TimetableBlock>> && res.isStale,
                changed:
                    res is ResourceData<List<TimetableBlock>> && res.changed,
                error: res is ResourceError
                    ? (res as ResourceError).error
                    : null,
              ),
            Expanded(
              child: res.map(
                loading: (_) =>
                    const Center(child: CircularProgressIndicator()),
                data: (blocks, _, _, _) => ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                      child: WeekGrid(
                        blocks: blocks,
                        absences: absences,
                        // 지난 학기는 '지금' 표시선이 의미가 없다.
                        highlightNow: !viewingOther,
                        onTap: (b) => showCourseDetail(
                          context,
                          b.course,
                          attendance: absences[b.course.attendKey],
                        ),
                      ),
                    ),
                    if (courses != null)
                      _CourseList(courses: courses, absences: absences),
                  ],
                ),
                error: (e, blocks, _) => blocks == null
                    ? _ErrorView(error: e)
                    : ListView(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: WeekGrid(
                              blocks: blocks,
                              absences: absences,
                              highlightNow: !viewingOther,
                              onTap: (b) => showCourseDetail(
                                context,
                                b.course,
                                attendance: absences[b.course.attendKey],
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 다른 학기를 보는 중임을 알리는 띠 — 눌러서 바로 현재 학기로 돌아올 수 있다.
class _OtherSemesterBanner extends StatelessWidget {
  const _OtherSemesterBanner({required this.semester, required this.onReset});
  final Semester semester;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.secondaryContainer,
      child: InkWell(
        onTap: onReset,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Icon(Icons.history, size: 16, color: scheme.onSecondaryContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${semester.label} 시간표를 보는 중',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSecondaryContainer,
                  ),
                ),
              ),
              Text(
                '현재 학기로',
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: scheme.onSecondaryContainer,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 학기 선택 시트. 서버에 "이 학번이 수강한 학기 목록" 을 주는 API 가 없어(
/// 의 년도/학기 콤보도 학생 데이터가 아니라 공통 범위다),
/// 연도·학기를 그냥 고르게 하고 없는 학기는 시간표 화면이 빈 상태로 보여준다
/// (수강내역이 0건인 학기는 빈 시간표가 정상이다).
class _SemesterPickerSheet extends StatefulWidget {
  const _SemesterPickerSheet({required this.current, required this.initial});
  final Semester current;
  final Semester initial;

  @override
  State<_SemesterPickerSheet> createState() => _SemesterPickerSheetState();
}

class _SemesterPickerSheetState extends State<_SemesterPickerSheet> {
  static const _hakgiOptions = [
    ('1', '1학기'),
    ('2', '2학기'),
    ('3', '하계 계절학기'),
    ('4', '동계 계절학기'),
  ];

  late int _year = int.tryParse(widget.initial.year) ?? DateTime.now().year;
  late String _hakgi = widget.initial.hakgi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final thisYear = int.tryParse(widget.current.year) ?? DateTime.now().year;
    // 최근 6개년 — 서버가 학생별 재학연도를 안 주므로 넉넉히 잡은 값(§ 주석).
    final years = [for (var y = thisYear; y > thisYear - 6; y--) y];

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: 16 + MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('학기 선택', style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final y in years)
                  ChoiceChip(
                    label: Text('$y'),
                    selected: y == _year,
                    onSelected: (_) => setState(() => _year = y),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (code, label) in _hakgiOptions)
                  ChoiceChip(
                    label: Text(label),
                    selected: code == _hakgi,
                    onSelected: (_) => setState(() => _hakgi = code),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, widget.current),
                  child: const Text('현재 학기로'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    Semester(
                      year: '$_year',
                      hakgi: _hakgi,
                      hakgiNm: _hakgiOptions
                          .firstWhere((h) => h.$1 == _hakgi)
                          .$2,
                      jucha: 1,
                    ),
                  ),
                  child: const Text('보기'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CourseList extends StatelessWidget {
  const _CourseList({required this.courses, this.absences = const {}});
  final List<Course> courses;
  final Map<String, CourseAttendance> absences;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Divider(height: 24),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '수강 과목 ${courses.length}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        ),
        for (final c in courses)
          ListTile(
            dense: true,
            title: Text(c.gwamokNm),
            subtitle: Text(
              '${c.professor} · ${c.room} · ${c.credits}학점'
              '${c.retake ? ' · 재수강' : ''}',
            ),
            trailing: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                AttendBadge(absences[c.attendKey]),
                Text(c.isuNm, style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
            onTap: () =>
                showCourseDetail(context, c, attendance: absences[c.attendKey]),
          ),
      ],
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.error});
  final Object error;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text('시간표를 불러오지 못했습니다\n$error', textAlign: TextAlign.center),
    ),
  );
}
