import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../common/stale_banner.dart';
import '../../core/cache/resource.dart';
import '../../data/library/library_models.dart';
import '../../data/library/library_repository.dart';

/// 도서관 공지사항 목록. 로그인 없이 된다.
class NoticesPage extends ConsumerStatefulWidget {
  const NoticesPage({super.key});

  @override
  ConsumerState<NoticesPage> createState() => _NoticesPageState();
}

class _NoticesPageState extends ConsumerState<NoticesPage> {
  int _page = 1;

  @override
  Widget build(BuildContext context) {
    final res =
        ref.watch(noticeListProvider(_page)).valueOrNull ??
        const ResourceLoading<NoticePage>();

    return Scaffold(
      appBar: AppBar(title: const Text('도서관 공지')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(noticeListProvider(_page)),
        child: Column(
          children: [
            StaleBanner(
              updatedAt: res.updatedAt,
              isStale: res is ResourceData<NoticePage> && res.isStale,
              changed: res is ResourceData<NoticePage> && res.changed,
              error: res is ResourceError<NoticePage> ? res.error : null,
            ),
            Expanded(
              child: res.map(
                loading: (v) => v == null
                    ? const Center(child: CircularProgressIndicator())
                    : _List(page: v, onPage: _go),
                data: (v, _, _, _) => _List(page: v, onPage: _go),
                error: (e, v, _) => v != null
                    ? _List(page: v, onPage: _go)
                    : _Failed(error: e),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _go(int p) => setState(() => _page = p);
}

class _List extends StatelessWidget {
  const _List({required this.page, required this.onPage});
  final NoticePage page;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.only(bottom: 24),
      itemCount: page.notices.length + 1,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (context, i) {
        if (i == page.notices.length) {
          return _Pager(
            page: page.page,
            lastPage: page.lastPage,
            onChange: onPage,
          );
        }
        return _NoticeTile(notice: page.notices[i]);
      },
    );
  }
}

class _NoticeTile extends StatelessWidget {
  const _NoticeTile({required this.notice});
  final LibraryNotice notice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => context.push('/library/notice/${notice.articleId}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (notice.pinned)
                        Container(
                          margin: const EdgeInsets.only(top: 2, right: 6),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            '공지',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onPrimaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      Expanded(
                        child: Text(
                          notice.title,
                          style: theme.textTheme.titleSmall,
                        ),
                      ),
                      if (notice.attachCount > 0)
                        Padding(
                          padding: const EdgeInsets.only(left: 6, top: 2),
                          child: Icon(
                            Icons.attach_file,
                            size: 15,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${notice.writer} · ${notice.date} · 조회 ${notice.views}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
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
  const _Failed({required this.error});
  final Object error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(32, 80, 32, 32),
      children: [
        Icon(
          Icons.campaign_outlined,
          size: 52,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 16),
        Text(
          '공지를 불러오지 못했습니다',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          '$error',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
