import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/stale_banner.dart';
import '../../core/cache/resource.dart';
import '../../data/schedule/academic_schedule.dart';
import '../../data/schedule/academic_schedule_repository.dart';
import '../shell/app_shell.dart';

typedef _Events = List<AcademicEvent>;

/// 한 칸 높이. 달마다 줄 수(5·6)가 달라도 화면이 들썩이지 않게 늘 6줄을 잡는다.
const _cellHeight = 50.0;

/// 학사일정 탭 — 월 달력 + 일정 목록. 좌우로 밀어 달을 넘긴다.
class AcademicSchedulePage extends ConsumerStatefulWidget {
  const AcademicSchedulePage({super.key});

  @override
  ConsumerState<AcademicSchedulePage> createState() =>
      _AcademicSchedulePageState();
}

class _AcademicSchedulePageState extends ConsumerState<AcademicSchedulePage> {
  /// PageView 인덱스 기준. 인덱스 = 기준 연도 1월부터 센 달 수.
  static const _baseYear = 2000;
  static int _indexOf(DateTime m) => (m.year - _baseYear) * 12 + m.month - 1;
  static DateTime _monthAt(int i) => DateTime(_baseYear + i ~/ 12, i % 12 + 1);

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  late DateTime _month;

  /// 고른 날. 없으면 목록이 그 달 전체를 보인다 — 처음부터 오늘을 고르면
  /// 일정 없는 날이 대부분이라 목록이 빈 채로 열린다(실기에서 확인).
  DateTime? _selected;
  late final PageController _pages;

  @override
  void initState() {
    super.initState();
    final t = _today;
    _month = DateTime(t.year, t.month);
    _pages = PageController(initialPage: _indexOf(_month));
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _onPage(int i) => setState(() {
    _month = _monthAt(i);
    _selected = null;
  });

  void _goToday() {
    final t = _today;
    _pages.jumpToPage(_indexOf(DateTime(t.year, t.month)));
  }

  void _step(int delta) => _pages.animateToPage(
    _indexOf(_month) + delta,
    duration: const Duration(milliseconds: 250),
    curve: Curves.easeOut,
  );

  Future<void> _refresh() async {
    final year = _month.year;
    await ref.read(academicScheduleRepositoryProvider).refresh(year);
    ref.invalidate(academicScheduleProvider(year));
  }

  @override
  Widget build(BuildContext context) {
    final res =
        ref.watch(academicScheduleProvider(_month.year)).valueOrNull ??
        const ResourceLoading<_Events>();
    final t = _today;
    final thisMonth = _month.year == t.year && _month.month == t.month;

    return Scaffold(
      appBar: KnutAppBar(
        title: '학사일정',
        actions: [
          if (!thisMonth)
            IconButton(
              key: const ValueKey('schedule-today'),
              tooltip: '오늘',
              icon: const Icon(Icons.today),
              onPressed: _goToday,
            ),
        ],
      ),
      body: Column(
        children: [
          StaleBanner(
            updatedAt: res.updatedAt,
            isStale: res is ResourceData<_Events> && res.isStale,
            changed: res is ResourceData<_Events> && res.changed,
            error: res is ResourceError<_Events> ? res.error : null,
          ),
          _MonthHeader(
            month: _month,
            onPrev: () => _step(-1),
            onNext: () => _step(1),
          ),
          const _WeekdayRow(),
          SizedBox(
            height: _cellHeight * 6,
            child: PageView.builder(
              controller: _pages,
              onPageChanged: _onPage,
              itemBuilder: (_, i) => _MonthGrid(
                month: _monthAt(i),
                today: t,
                selected: _selected,
                onTap: (d) =>
                    setState(() => _selected = _selected == d ? null : d),
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refresh,
              child: _EventList(
                res: res,
                month: _month,
                selected: _selected,
                today: t,
                onShowMonth: () => setState(() => _selected = null),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.onPrev,
    required this.onNext,
  });
  final DateTime month;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
      child: Row(
        children: [
          IconButton(
            tooltip: '이전 달',
            icon: const Icon(Icons.chevron_left),
            onPressed: onPrev,
          ),
          Expanded(
            child: Text(
              '${month.year}년 ${month.month}월',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            tooltip: '다음 달',
            icon: const Icon(Icons.chevron_right),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

Color _sundayColor(ColorScheme s) => s.error;
const _saturdayColor = Color(0xFF3B6FD8);

class _WeekdayRow extends StatelessWidget {
  const _WeekdayRow();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const names = ['일', '월', '화', '수', '목', '금', '토'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Text(
                names[i],
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: i == 0
                      ? _sundayColor(theme.colorScheme)
                      : i == 6
                      ? _saturdayColor
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 한 달 격자. 이웃 달이 다른 해일 수 있어 칸마다 자기 연도를 구독한다.
class _MonthGrid extends ConsumerWidget {
  const _MonthGrid({
    required this.month,
    required this.today,
    required this.selected,
    required this.onTap,
  });
  final DateTime month;
  final DateTime today;
  final DateTime? selected;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all =
        ref.watch(academicScheduleProvider(month.year)).valueOrNull?.value ??
        const <AcademicEvent>[];
    final events = [
      for (final e in all)
        if (e.overlapsMonth(month.year, month.month)) e,
    ];
    final offset = DateTime(month.year, month.month).weekday % 7; // 일요일 시작
    final days = DateUtils.getDaysInMonth(month.year, month.month);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(
        children: [
          for (var row = 0; row < 6; row++)
            SizedBox(
              height: _cellHeight,
              child: Row(
                children: [
                  for (var col = 0; col < 7; col++)
                    Expanded(
                      child: _cell(
                        context,
                        row * 7 + col - offset + 1,
                        col,
                        days,
                        events,
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(
    BuildContext context,
    int day,
    int col,
    int days,
    List<AcademicEvent> events,
  ) {
    if (day < 1 || day > days) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final d = DateTime(month.year, month.month, day);
    final dayEvents = [
      for (final e in events)
        if (e.covers(d)) e,
    ];
    final holiday = dayEvents.any((e) => e.isHoliday);
    final isSelected = selected == d;
    final isToday = today == d;

    final numberColor = isSelected
        ? scheme.onPrimary
        : col == 0 || holiday
        ? _sundayColor(scheme)
        : col == 6
        ? _saturdayColor
        : scheme.onSurface;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () => onTap(d),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isSelected ? scheme.primary : null,
              border: isToday && !isSelected
                  ? Border.all(color: scheme.primary, width: 1.5)
                  : null,
            ),
            child: Text(
              '$day',
              style: TextStyle(
                fontSize: 14,
                color: numberColor,
                fontWeight: isToday || isSelected
                    ? FontWeight.w700
                    : FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(height: 3),
          SizedBox(
            height: 6,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final e in dayEvents.take(3))
                  Container(
                    width: 5,
                    height: 5,
                    margin: const EdgeInsets.symmetric(horizontal: 1),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _eventColor(scheme, e),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

Color _eventColor(ColorScheme s, AcademicEvent e) =>
    e.isHoliday ? s.error : s.primary;

class _EventList extends StatelessWidget {
  const _EventList({
    required this.res,
    required this.month,
    required this.selected,
    required this.today,
    required this.onShowMonth,
  });
  final Resource<_Events> res;
  final DateTime month;
  final DateTime? selected;
  final DateTime today;
  final VoidCallback onShowMonth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final all = res.value;
    final sel = selected;

    if (all == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(32, 40, 32, 32),
        children: [
          if (res is ResourceError<_Events>) ...[
            Text(
              '학사일정을 불러오지 못했습니다',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            Text(
              '${(res as ResourceError<_Events>).error}',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ] else
            const Center(child: CircularProgressIndicator()),
        ],
      );
    }

    final list = [
      for (final e in all)
        if (sel != null
            ? e.covers(sel)
            : e.overlapsMonth(month.year, month.month))
          e,
    ];

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 8, 4),
          child: Row(
            children: [
              Text(
                sel != null
                    ? '${sel.month}월 ${sel.day}일 (${weekdayKo(sel)})'
                    : '${month.month}월 일정',
                style: theme.textTheme.titleSmall,
              ),
              const SizedBox(width: 6),
              Text(
                '${list.length}',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const Spacer(),
              if (sel != null)
                TextButton(
                  onPressed: onShowMonth,
                  child: Text('${month.month}월 전체'),
                ),
            ],
          ),
        ),
        if (list.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 28),
            child: Text(
              sel != null ? '이 날은 학사일정이 없습니다' : '이 달은 학사일정이 없습니다',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final e in list) _EventTile(event: e, today: today),
      ],
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.event, required this.today});
  final AcademicEvent event;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dday = ddayLabel(event, today);
    final past = event.end.isBefore(today);

    return Opacity(
      opacity: past ? 0.5 : 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 38,
              decoration: BoxDecoration(
                color: _eventColor(scheme, event),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(event.title, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 2),
                  Text(
                    fmtEventRange(event),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (dday.isNotEmpty)
              Text(
                dday,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: dday.startsWith('D-')
                      ? scheme.onSurfaceVariant
                      : scheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
