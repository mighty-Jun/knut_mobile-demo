import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/stale_banner.dart';
import '../../core/cache/resource.dart';
import '../../data/library/library_models.dart';
import '../../data/library/library_repository.dart';
import 'loan_tile.dart';

/// 내 대출 현황. `mylibrary/Circulation.ax` 를 긁어 온다(세션 필요).
class LoansPage extends ConsumerWidget {
  const LoansPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final res =
        ref.watch(myLoansProvider).valueOrNull ??
        const ResourceLoading<MyLoans>();

    return Scaffold(
      appBar: AppBar(title: const Text('대출 조회')),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(libraryRepositoryProvider).refreshLoans();
          ref.invalidate(myLoansProvider);
        },
        child: Column(
          children: [
            StaleBanner(
              updatedAt: res.updatedAt,
              isStale: res is ResourceData<MyLoans> && res.isStale,
              changed: res is ResourceData<MyLoans> && res.changed,
              error: res is ResourceError<MyLoans> ? res.error : null,
            ),
            Expanded(
              child: res.map(
                loading: (v) => v == null
                    ? const Center(child: CircularProgressIndicator())
                    : _Body(my: v),
                data: (v, _, _, _) => _Body(my: v),
                error: (e, v, _) => v != null ? _Body(my: v) : _Failed(error: e),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.my});
  final MyLoans my;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        if (my.overdueCount > 0)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: Icon(
                Icons.warning_amber_rounded,
                color: theme.colorScheme.onErrorContainer,
              ),
              title: Text(
                '연체 ${my.overdueCount}권',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
              subtitle: Text(
                '연체 중에는 대출·연장이 막힙니다.',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '대출 중 ${my.loans.length}권',
              style: theme.textTheme.titleMedium,
            ),
            const Spacer(),
            Text(
              '대출가능 ${my.remaining()}/$undergraduateLoanLimit권',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (my.loans.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              '대출 중인 자료가 없습니다.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final l in my.loans) LoanTile(loan: l),
        if (my.reserves.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('예약 ${my.reserves.length}건', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final r in my.reserves)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(r.title),
                subtitle: Text(
                  [
                    if (r.reservedAt.isNotEmpty) '예약 ${r.reservedAt}',
                    if (r.rank.isNotEmpty) '순위 ${r.rank}',
                  ].join(' · '),
                ),
              ),
            ),
        ],
      ],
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
          Icons.menu_book_outlined,
          size: 52,
          color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 16),
        Text(
          '대출 내역을 불러오지 못했습니다',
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
