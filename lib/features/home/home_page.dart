import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../common/now.dart';
import '../../common/stale_banner.dart';
import '../../core/demo/demo_profile.dart';
import '../../core/cache/resource.dart';
import '../../data/semester/semester.dart';
import '../../data/timetable/class_changes.dart';
import '../../data/timetable/display_day.dart';
import '../../data/timetable/course.dart';
import '../../data/timetable/timetable_repository.dart';
import '../bus/bus_card.dart';
import '../../data/bus/bus_repository.dart';
import '../shell/app_shell.dart';
import '../timetable/next_class.dart';
import 'today_changes.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sem = ref.watch(currentSemesterProvider).valueOrNull;
    final upcoming = ref.watch(upcomingClassProvider);
    final coursesRes = ref.watch(coursesProvider).valueOrNull;
    final courses = coursesRes?.value;
    final homeDay = ref.watch(homeDayProvider);

    return Scaffold(
      appBar: const KnutAppBar(title: '홈'),
      body: Column(
        children: [
          StaleBanner(
            updatedAt: coursesRes?.updatedAt,
            isStale:
                coursesRes is ResourceData<List<Course>> && coursesRes.isStale,
            changed:
                coursesRes is ResourceData<List<Course>> && coursesRes.changed,
            error: coursesRes is ResourceError<List<Course>>
                ? coursesRes.error
                : null,
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                final s = await ref.read(currentSemesterProvider.future);
                await ref.read(timetableRepositoryProvider).refresh(s);
                ref.invalidate(coursesProvider);
                ref.invalidate(hyubogangRecordsProvider);
                ref.invalidate(busLiveProvider);
              },
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _Greeting(studentId: DemoProfile.name, semester: sem),
                  const SizedBox(height: 12),
                  _NextClassCard(upcoming: upcoming),
                  const SizedBox(height: 12),
                  if (courses != null)
                    _TodayList(courses: courses, display: homeDay),
                  const SizedBox(height: 12),
                  const BusCard(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  const _Greeting({this.studentId, this.semester});
  final String? studentId;
  final Semester? semester;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(studentId ?? '-', style: Theme.of(context).textTheme.titleMedium),
        if (semester != null)
          Text(
            '${semester!.label} · ${semester!.jucha}주차',
            style: Theme.of(context).textTheme.bodySmall,
          ),
      ],
    );
  }
}

class _NextClassCard extends ConsumerWidget {
  const _NextClassCard({this.upcoming});
  final UpcomingClass? upcoming;

  static const _day = ['', '월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    if (upcoming == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('예정된 수업이 없습니다'),
        ),
      );
    }
    final b = upcoming!.block;
    final now = knutNow();
    final label = upcoming!.isNow
        ? '진행 중'
        : (b.weekday == now.weekday ? '다음 수업' : '${_day[b.weekday]}요일');

    return Card(
      color: upcoming!.isNow ? scheme.primaryContainer : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/attend?gwamok=${b.course.gwamokCd}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(color: scheme.primary),
              ),
              const SizedBox(height: 4),
              Text(
                b.course.gwamokNm,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text('${_hm(b.start)} ~ ${_hm(b.end)} · ${b.course.room}'),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: () =>
                          context.push('/attend?gwamok=${b.course.gwamokCd}'),
                      icon: const Icon(Icons.how_to_reg_outlined, size: 18),
                      label: const Text('출결하기'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _hm(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

enum _Change { makeup, cancelled }

/// 오늘 시간표 = 정규 수업 + 휴보강 반영(보강 칸 추가, 휴강 줄긋기).
class _TodayList extends StatelessWidget {
  const _TodayList({required this.courses, required this.display});
  final List<Course> courses;
  final DisplayDay display;

  DateTime get day => display.day;
  DayChanges get changes => display.changes;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  String get _title {
    final label = switch (display.offset) {
      0 => '오늘 시간표',
      1 => '내일 시간표',
      _ => '${day.month}월 ${day.day}일 (${_weekdays[day.weekday - 1]}) 시간표',
    };
    return debugNowOverride == null ? label : '$label · 시각 고정(테스트)';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const unknown = 1 << 20;
    final rows = <(int, Widget)>[
      for (final b in buildBlocks(
        courses,
      ).where((b) => b.weekday == day.weekday))
        (
          b.startMinutes,
          _row(
            context,
            time: _hm(b.startMinutes),
            name: b.course.gwamokNm,
            room: b.course.room.replaceAll(RegExp(r'\s*\(.*'), ''),
            change: changes.cancelled.contains(b.course.gwamokCd)
                ? _Change.cancelled
                : null,
          ),
        ),
      for (final m in changes.makeups)
        (
          m.startMinutes ?? unknown,
          _row(
            context,
            time: m.timeKnown ? _hm(m.startMinutes!) : '미정',
            name: m.gwamokNm,
            room: m.room,
            change: _Change.makeup,
          ),
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_title, style: theme.textTheme.titleSmall),
            if (display.offset > 0 && display.skippedHolidays.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '휴일 건너뜀: ${display.skippedHolidays.join(', ')}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              const Text('오늘 수업 없음')
            else
              for (final r in rows) r.$2,
          ],
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context, {
    required String time,
    required String name,
    required String room,
    _Change? change,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cancelled = change == _Change.cancelled;
    final muted = cancelled ? scheme.onSurfaceVariant : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 46,
            child: Text(
              time,
              style: theme.textTheme.bodySmall?.copyWith(color: muted),
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    name,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: muted,
                      decoration: cancelled ? TextDecoration.lineThrough : null,
                    ),
                  ),
                ),
                if (change != null) ...[
                  const SizedBox(width: 6),
                  _ChangeTag(change),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(room, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
        ],
      ),
    );
  }

  static String _hm(int minutes) =>
      '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
      '${(minutes % 60).toString().padLeft(2, '0')}';
}

class _ChangeTag extends StatelessWidget {
  const _ChangeTag(this.change);
  final _Change change;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final makeup = change == _Change.makeup;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: makeup ? scheme.tertiaryContainer : scheme.errorContainer,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        makeup ? '보강' : '휴강',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: makeup ? scheme.onTertiaryContainer : scheme.onErrorContainer,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
