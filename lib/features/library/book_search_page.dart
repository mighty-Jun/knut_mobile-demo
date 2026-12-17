import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/library/library_models.dart';
import '../../data/library/library_repository.dart';

/// 자료검색 결과. 로그인 없이 된다.
class BookSearchPage extends ConsumerStatefulWidget {
  const BookSearchPage({super.key, required this.query});

  final String query;

  @override
  ConsumerState<BookSearchPage> createState() => _BookSearchPageState();
}

class _BookSearchPageState extends ConsumerState<BookSearchPage> {
  late final TextEditingController _q = TextEditingController(
    text: widget.query,
  );
  late String _query = widget.query;
  int _page = 1;

  /// 고른 좁히기 조건. null = 전체.
  FacetOption? _branch;
  FacetOption? _type;

  static const _pageSize = 20;

  String get _filter => buildFilter([_branch, _type]);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _submit() {
    final v = _q.text.trim();
    if (v.isEmpty) return;
    setState(() {
      _query = v;
      _page = 1;
      // 질의가 바뀌면 이전 질의의 선택지는 뜻이 없다.
      _branch = null;
      _type = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final async = ref.watch(
      bookSearchProvider((query: _query, page: _page, filter: _filter)),
    );

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _q,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _submit(),
          decoration: const InputDecoration(
            hintText: '자료 검색',
            border: InputBorder.none,
          ),
        ),
        actions: [
          IconButton(icon: const Icon(Icons.search), onPressed: _submit),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Failed(
          error: e,
          onRetry: () => ref.invalidate(
            bookSearchProvider((query: _query, page: _page, filter: _filter)),
          ),
        ),
        data: (page) {
          if (page.hits.isEmpty) {
            return Column(
              children: [
                _FilterBar(
                  query: _query,
                  branch: _branch,
                  type: _type,
                  onPick: _pick,
                ),
                Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Text(
                        _filter.isEmpty
                            ? '"$_query" 검색 결과가 없습니다.'
                            : '조건에 맞는 결과가 없습니다.\n필터를 풀어 보세요.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge,
                      ),
                    ),
                  ),
                ),
              ],
            );
          }
          final lastPage = (page.totalCount / _pageSize).ceil();
          return Column(
            children: [
              _FilterBar(
                query: _query,
                branch: _branch,
                type: _type,
                onPick: _pick,
              ),
              Expanded(child: _buildList(page, lastPage, theme)),
            ],
          );
        },
      ),
    );
  }

  void _pick({FacetOption? branch, FacetOption? type, required bool isBranch}) {
    setState(() {
      if (isBranch) {
        _branch = branch;
      } else {
        _type = type;
      }
      _page = 1; // 조건이 바뀌면 쪽수도 처음으로
    });
  }

  Widget _buildList(SearchPage page, int lastPage, ThemeData theme) {
    return ListView.separated(
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 24),
            itemCount: page.hits.length + 2,
            separatorBuilder: (_, i) =>
                i == 0 ? const SizedBox.shrink() : const Divider(height: 1),
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                  child: Text(
                    '전체 ${page.totalCount}건 · $_page/$lastPage 쪽',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              if (i == page.hits.length + 1) {
                return _Pager(
                  page: _page,
                  lastPage: lastPage,
                  onChange: (p) => setState(() => _page = p),
                );
              }
              return _HitTile(hit: page.hits[i - 1]);
            },
    );
  }
}

/// 소장기관 · 컨텐츠 유형 두 가지만 둔다. 더 늘리면 화면이 무거워지고,
/// 실제로 자료를 찾을 때 가르는 것은 이 둘이다.
class _FilterBar extends ConsumerWidget {
  const _FilterBar({
    required this.query,
    required this.branch,
    required this.type,
    required this.onPick,
  });

  final String query;
  final FacetOption? branch;
  final FacetOption? type;
  final void Function({
    FacetOption? branch,
    FacetOption? type,
    required bool isBranch,
  })
  onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final facets = ref.watch(searchFacetsProvider(query)).valueOrNull;
    if (facets == null || facets.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 52,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        children: [
          _FilterChip(
            label: branch?.label ?? '소장기관',
            selected: branch != null,
            onTap: () => _open(context, facets.branches, true),
          ),
          const SizedBox(width: 8),
          _FilterChip(
            label: type?.label ?? '컨텐츠 유형',
            selected: type != null,
            onTap: () => _open(context, facets.types, false),
          ),
        ],
      ),
    );
  }

  Future<void> _open(
    BuildContext context,
    List<FacetOption> options,
    bool isBranch,
  ) async {
    if (options.isEmpty) return;
    final current = isBranch ? branch : type;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: const Text('전체'),
              trailing: current == null ? const Icon(Icons.check) : null,
              onTap: () {
                Navigator.pop(sheet);
                onPick(branch: null, type: null, isBranch: isBranch);
              },
            ),
            for (final o in options)
              ListTile(
                title: Text(o.label),
                subtitle: Text('${o.count}건'),
                trailing: o.filter == current?.filter
                    ? const Icon(Icons.check)
                    : null,
                onTap: () {
                  Navigator.pop(sheet);
                  onPick(
                    branch: isBranch ? o : null,
                    type: isBranch ? null : o,
                    isBranch: isBranch,
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(
        selected ? Icons.filter_alt : Icons.filter_alt_outlined,
        size: 18,
      ),
      label: Text(label),
      onPressed: onTap,
      backgroundColor: selected
          ? Theme.of(context).colorScheme.secondaryContainer
          : null,
    );
  }
}

class _HitTile extends StatelessWidget {
  const _HitTile({required this.hit});
  final SearchHit hit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final available = hit.available;
    return InkWell(
      onTap: () => context.push('/library/book/${hit.cid}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hit.title, style: theme.textTheme.titleSmall),
                  if (hit.detail.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      hit.detail,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      if (hit.materialType.isNotEmpty)
                        _Chip(text: hit.materialType),
                      if (hit.branch.isNotEmpty) _Chip(text: hit.branch),
                      if (hit.callNo.isNotEmpty)
                        Text(
                          hit.callNo,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      if (hit.status.isNotEmpty)
                        Text(
                          hit.status,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: available
                                ? theme.colorScheme.primary
                                : theme.colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(text, style: theme.textTheme.labelSmall),
    );
  }
}

class _Pager extends StatelessWidget {
  const _Pager({
    required this.page,
    required this.lastPage,
    required this.onChange,
  });

  final int page;
  final int lastPage;
  final ValueChanged<int> onChange;

  @override
  Widget build(BuildContext context) {
    if (lastPage <= 1) return const SizedBox(height: 12);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton.icon(
            onPressed: page > 1 ? () => onChange(page - 1) : null,
            icon: const Icon(Icons.chevron_left),
            label: const Text('이전'),
          ),
          const SizedBox(width: 12),
          Text('$page / $lastPage'),
          const SizedBox(width: 12),
          TextButton.icon(
            onPressed: page < lastPage ? () => onChange(page + 1) : null,
            icon: const Icon(Icons.chevron_right),
            label: const Text('다음'),
          ),
        ],
      ),
    );
  }
}

class _Failed extends StatelessWidget {
  const _Failed({required this.error, required this.onRetry});
  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 14),
            Text('검색하지 못했습니다', style: theme.textTheme.titleMedium),
            const SizedBox(height: 6),
            Text(
              '$error',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonal(onPressed: onRetry, child: const Text('다시 시도')),
          ],
        ),
      ),
    );
  }
}
