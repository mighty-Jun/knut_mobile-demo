import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/academic/academic_menu.dart';
import '../shell/app_shell.dart';
import 'academic_view_mode.dart';

/// 학사 탭 — 통합정보시스템 전체 메뉴 디렉토리 (검색 + 카테고리).
/// 앱에 구현된 화면은 바로 이동, 나머지는 목록만 노출("형태만").
class AcademicPage extends ConsumerStatefulWidget {
  const AcademicPage({super.key});

  @override
  ConsumerState<AcademicPage> createState() => _AcademicPageState();
}

class _AcademicPageState extends ConsumerState<AcademicPage> {
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  static const _catIcons = <String, IconData>{
    '수강': Icons.menu_book_outlined,
    '성적': Icons.school_outlined,
    '등록': Icons.receipt_long_outlined,
    '장학': Icons.volunteer_activism_outlined,
    '생활관': Icons.bed_outlined,
    '학생지원': Icons.groups_outlined,
    '교직': Icons.cast_for_education_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(academicMenusProvider);
    final mode = ref.watch(academicViewModeProvider);
    final tile = mode == AcademicViewMode.tile;

    return Scaffold(
      appBar: KnutAppBar(
        title: '통합정보시스템',
        actions: [
          IconButton(
            tooltip: tile ? '목록으로 보기' : '타일로 보기',
            icon: Icon(tile ? Icons.view_list_outlined : Icons.grid_view),
            onPressed: () =>
                ref.read(academicViewModeProvider.notifier).toggle(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _q = v.trim()),
              decoration: InputDecoration(
                hintText: '메뉴 검색 (예: 휴학, 장학, 외박)',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _q.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _search.clear();
                          setState(() => _q = '');
                        },
                      ),
                isDense: true,
                border: const OutlineInputBorder(),
              ),
            ),
          ),
          Expanded(
            child: async.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('메뉴를 불러오지 못했습니다\n$e')),
              data: (menus) => _q.isNotEmpty
                  ? _SearchList(
                      menus: menus.where((m) => m.name.contains(_q)).toList(),
                      onTap: _open,
                    )
                  : tile
                  ? _CategoryGrid(
                      menus: menus,
                      catIcons: _catIcons,
                      onTap: _open,
                    )
                  : _CategoryList(
                      menus: menus,
                      catIcons: _catIcons,
                      onTap: _open,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  void _open(AcademicMenu m) {
    if (m.implemented) {
      final r = m.route!;
      // 셸 브랜치가 아닌 라우트는 push (탭 위에 쌓기).
      if (r != '/timetable') {
        context.push(r);
      } else {
        context.go(r);
      }
      return;
    }
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(m.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              '${m.category}${m.isForm ? ' · 신청/작성' : ' · 조회'}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 16),
            const Text('아직 앱에서 지원하지 않는 메뉴입니다.\n통합정보시스템(웹)에서 이용해 주세요.'),
            const SizedBox(height: 8),
            Text(
              '메뉴 코드 ${m.code}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 큰 섹션(학적·수강·성적…)만 타일로 보여준다. 메뉴를 한 번에 늘어놓는 대신
/// 섹션을 누르면 그 안의 목록을 시트로 띄운다.
class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({
    required this.menus,
    required this.catIcons,
    required this.onTap,
  });
  final List<AcademicMenu> menus;
  final Map<String, IconData> catIcons;
  final void Function(AcademicMenu) onTap;

  @override
  Widget build(BuildContext context) {
    final cats = <String, List<AcademicMenu>>{};
    for (final m in menus) {
      cats.putIfAbsent(m.category, () => []).add(m);
    }
    final entries = cats.entries.toList();
    final cols = (MediaQuery.sizeOf(context).width / 150).floor().clamp(2, 4);

    return GridView.count(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
      crossAxisCount: cols,
      childAspectRatio: 1.15,
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      children: [
        for (final e in entries)
          _CategoryTile(
            category: e.key,
            menus: e.value,
            icon: catIcons[e.key] ?? Icons.folder_outlined,
            onTap: onTap,
          ),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({
    required this.category,
    required this.menus,
    required this.icon,
    required this.onTap,
  });
  final String category;
  final List<AcademicMenu> menus;
  final IconData icon;
  final void Function(AcademicMenu) onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final done = menus.where((m) => m.implemented).length;

    return Material(
      color: t.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _openSheet(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: done > 0
                      ? t.colorScheme.primaryContainer
                      : t.colorScheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 21,
                  color: done > 0
                      ? t.colorScheme.onPrimaryContainer
                      : t.colorScheme.outline,
                ),
              ),
              const Spacer(),
              // 메뉴 개수·지원 개수는 사용자에게 쓸모없어 뺐다. 그 자리만큼 이름을 키우되
              // 앱바 제목(titleLarge 22)보다는 작게.
              Text(
                category,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.titleLarge?.copyWith(fontSize: 19),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (_, controller) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: 20,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    category,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${menus.length}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.only(bottom: 12),
                children: [
                  for (final m in menus)
                    _MenuRow(
                      menu: m,
                      onTap: (menu) {
                        Navigator.pop(sheetContext);
                        onTap(menu);
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryList extends StatelessWidget {
  const _CategoryList({
    required this.menus,
    required this.catIcons,
    required this.onTap,
  });
  final List<AcademicMenu> menus;
  final Map<String, IconData> catIcons;
  final void Function(AcademicMenu) onTap;

  @override
  Widget build(BuildContext context) {
    final cats = <String, List<AcademicMenu>>{};
    for (final m in menus) {
      cats.putIfAbsent(m.category, () => []).add(m);
    }
    final entries = cats.entries.toList();

    return ListView.builder(
      itemCount: entries.length,
      itemBuilder: (context, i) {
        final e = entries[i];
        final done = e.value.where((m) => m.implemented).length;
        return ExpansionTile(
          leading: Icon(catIcons[e.key] ?? Icons.folder_outlined),
          title: Text(e.key),
          subtitle: Text(
            done > 0 ? '${e.value.length}개 · $done개 지원' : '${e.value.length}개',
          ),
          initiallyExpanded: done > 0,
          children: [
            for (final m in e.value)
              _MenuRow(menu: m, onTap: onTap, indented: true),
          ],
        );
      },
    );
  }
}

class _SearchList extends StatelessWidget {
  const _SearchList({required this.menus, required this.onTap});
  final List<AcademicMenu> menus;
  final void Function(AcademicMenu) onTap;

  @override
  Widget build(BuildContext context) {
    if (menus.isEmpty) {
      return const Center(child: Text('검색 결과 없음'));
    }
    return ListView(
      children: [
        for (final m in menus)
          _MenuRow(menu: m, onTap: onTap, showCategory: true),
      ],
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.menu,
    required this.onTap,
    this.showCategory = false,
    this.indented = false,
  });
  final AcademicMenu menu;
  final void Function(AcademicMenu) onTap;

  /// 검색 결과처럼 섹션이 섞여 나올 때만 카테고리를 부제로.
  final bool showCategory;

  /// 목록 보기의 ExpansionTile 안에서는 한 단 들여쓴다.
  final bool indented;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // 부제를 뺀 만큼 제목을 키운다. '신청/작성'은 메뉴 이름에 이미 "신청"이
    // 들어간 경우가 대부분이라 한 줄을 더 쓸 값어치가 없었다.
    return ListTile(
      dense: true,
      minVerticalPadding: 10,
      contentPadding: EdgeInsets.only(left: indented ? 32 : 16, right: 16),
      title: Text(menu.name, style: theme.textTheme.titleMedium),
      subtitle: showCategory ? Text(menu.category) : null,
      trailing: menu.implemented
          ? Icon(Icons.chevron_right, color: scheme.primary)
          : Text(
              '준비 중',
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
      onTap: () => onTap(menu),
    );
  }
}
