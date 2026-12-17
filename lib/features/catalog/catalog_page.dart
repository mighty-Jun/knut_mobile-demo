import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog/catalog_course.dart';
import '../../data/catalog/catalog_repository.dart';
import '../../data/semester/semester.dart';
import 'catalog_detail_sheet.dart';
import 'catalog_filter_sheet.dart';
import 'facility_schedule_tab.dart';

/// 강좌개설현황 — 학교가 개설한 모든 강좌 검색 / 강의실·교수님 시간표.
class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('강좌개설현황'),
          bottom: TabBar(
            tabs: const [
              Tab(text: '검색'),
              Tab(text: '강의실'),
              Tab(text: '교수님'),
            ],
            labelColor: t.colorScheme.primary,
          ),
        ),
        body: const TabBarView(
          children: [
            _CatalogSearchTab(),
            FacilityScheduleTab(kind: FacilityKind.room),
            FacilityScheduleTab(kind: FacilityKind.professor),
          ],
        ),
      ),
    );
  }
}

class _CatalogSearchTab extends ConsumerStatefulWidget {
  const _CatalogSearchTab();

  @override
  ConsumerState<_CatalogSearchTab> createState() => _CatalogSearchTabState();
}

class _CatalogSearchTabState extends ConsumerState<_CatalogSearchTab> {
  final _keyword = TextEditingController();

  CatalogFilters _filters = const CatalogFilters();

  bool _loading = false;
  String? _error;
  List<CatalogCourse>? _result;

  @override
  void initState() {
    super.initState();
    ref.read(currentSemesterProvider.future).then((s) {
      if (!mounted) return;
      setState(
        () => _filters = _filters.copyWith(year: s.year, hakgi: s.hakgi),
      );
    });
  }

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  Future<void> _openFilters() async {
    final combos = ref.read(catalogCombosProvider).valueOrNull;
    final next = await showCatalogFilters(
      context,
      current: _filters,
      campus: combos?.campus ?? const [],
      gyogwa: combos?.gyogwa ?? const [],
      haknyeon: combos?.haknyeon ?? const [],
    );
    if (next == null || !mounted) return;
    setState(() => _filters = next);
    _search();
  }

  Future<void> _search() async {
    if (_filters.year.isEmpty || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await ref
          .read(catalogRepositoryProvider)
          .search(
            CatalogQuery(
              year: _filters.year,
              hakgi: _filters.hakgi,
              keyword: _keyword.text.trim(),
              campusGb: _filters.campus,
              gyogwaGb: _filters.gyogwa,
              haknyeon: _filters.haknyeon,
            ),
          );
      if (mounted) setState(() => _result = list);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final combos = ref.watch(catalogCombosProvider).valueOrNull;
    final chips = _filters.chips(
      campusItems: combos?.campus ?? const [],
      gyogwaItems: combos?.gyogwa ?? const [],
      haknyeonItems: combos?.haknyeon ?? const [],
    );
    final t = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _keyword,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _search(),
                      decoration: const InputDecoration(
                        hintText: '과목명 검색',
                        isDense: true,
                        prefixIcon: Icon(Icons.search, size: 20),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _loading ? null : _search,
                    child: _loading
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('조회'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: _openFilters,
                    icon: const Icon(Icons.tune, size: 18),
                    label: Text(
                      _filters.activeCount == 0
                          ? '필터'
                          : '필터 ${_filters.activeCount}',
                    ),
                    style: OutlinedButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: _filters.activeCount > 0
                          ? t.colorScheme.primary
                          : null,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      chips.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: t.textTheme.labelMedium?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _body()),
      ],
    );
  }

  Widget _body() {
    if (_loading && _result == null) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    final r = _result;
    if (r == null) {
      return const Center(child: Text('조건을 정하고 조회하세요.'));
    }
    if (r.isEmpty) {
      return const Center(child: Text('결과가 없습니다.'));
    }
    return Column(
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              '${r.length}개 강좌',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: r.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) =>
                _Row(c: r[i], onTap: () => showCatalogDetail(context, r[i])),
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.c, required this.onTap});
  final CatalogCourse c;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final full = c.jehanInwon > 0 && c.sinchInwon >= c.jehanInwon;
    return ListTile(
      onTap: onTap,
      dense: true,
      title: Text(
        c.gwamokNm,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          decoration: c.isClosed ? TextDecoration.lineThrough : null,
        ),
      ),
      subtitle: Text(
        [
          if (c.hakgwaNm.isNotEmpty) c.hakgwaNm,
          if (c.gyosuNm.isNotEmpty) c.gyosuNm,
          if (c.timeNm.isNotEmpty) c.timeNm,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            '${c.sinchInwon}/${c.jehanInwon}',
            style: t.textTheme.labelMedium?.copyWith(
              color: full
                  ? t.colorScheme.error
                  : t.colorScheme.onSurfaceVariant,
              fontWeight: full ? FontWeight.bold : null,
            ),
          ),
          Text(
            [
              if (c.isuNm.isNotEmpty) c.isuNm,
              if (c.hakjeom.isNotEmpty) '${c.hakjeom}학점',
            ].join(' '),
            style: t.textTheme.labelSmall?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
