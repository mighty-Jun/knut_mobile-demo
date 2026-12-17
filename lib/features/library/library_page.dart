import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/cache/resource.dart';
import '../../data/library/library_models.dart';
import '../../data/library/library_repository.dart';
import '../../data/library/seat_models.dart';
import '../../data/library/seat_repository.dart';
import '../shell/app_shell.dart';
import 'loan_tile.dart';

/// 도서관 탭 — 허브 화면.
///
/// 셋을 한 자리에 둔다: 자료검색 · 내 대출 · 열람실 좌석.
/// 좌석은 원천이 아예 다르고(NICOM JSON, 로그인 불필요) 화면도 무거워
/// 잔여석 카드를 **버튼**으로 두고 별도 화면으로 넘긴다.
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _search() {
    final q = _q.text.trim();
    if (q.isEmpty) return;
    context.push('/library/search?q=${Uri.encodeQueryComponent(q)}');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KnutAppBar(title: '도서관'),
      body: RefreshIndicator(
        onRefresh: () async {
          await ref.read(seatRepositoryProvider).refresh();
          ref.invalidate(seatStatusProvider);
          try {
            await ref.read(libraryRepositoryProvider).refreshLoans();
          } catch (_) {
            // 대출조회는 세션이 필요해 실패할 수 있다. 좌석까지 막지 않는다.
          }
          ref.invalidate(myLoansProvider);
          ref.invalidate(noticeListProvider(1));
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            TextField(
              controller: _q,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _search(),
              decoration: InputDecoration(
                hintText: '자료 검색 (책 제목, 저자)',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: _search,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const _NoticeCard(),
            const SizedBox(height: 18),
            const _SeatButton(),
            const SizedBox(height: 18),
            const _LoanSection(),
          ],
        ),
      ),
    );
  }
}

/// 잔여석 카드 = 열람실 화면으로 가는 버튼.
class _SeatButton extends ConsumerWidget {
  const _SeatButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final status =
        (ref.watch(seatStatusProvider).valueOrNull ??
                const ResourceLoading<SeatStatus>())
            .value;

    final remain = status?.remainCount;
    final total = status?.totalCount;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/library/seats'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 16, 12, 18),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 서버가 주는 이름은 `한국교통대학교` 라 어느 캠퍼스인지
                    // 알 수 없다. 이 좌석 서버에는 **중앙도서관(충주) 3층**
                    // 열람실만 있으므로(§4) 그대로 밝혀 적는다.
                    Text(
                      '충주캠퍼스 열람실',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (remain == null)
                      Text('좌석 현황 보기', style: theme.textTheme.titleMedium)
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$remain',
                            style: theme.textTheme.displaySmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: remain == 0
                                  ? theme.colorScheme.error
                                  : theme.colorScheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '/ $total석 남음',
                            style: theme.textTheme.titleMedium,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// 최근 공지 한 줄. 누르면 목록.
class _NoticeCard extends ConsumerWidget {
  const _NoticeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final latest = ref
        .watch(noticeListProvider(1))
        .valueOrNull
        ?.value
        ?.notices
        .firstOrNull;

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => context.push('/library/notices'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              const Icon(Icons.campaign_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('도서관 공지', style: theme.textTheme.titleSmall),
                    if (latest != null) ...[
                      const SizedBox(height: 3),
                      Text(
                        latest.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// 내 대출 — 화면에 자리가 남으므로 요약 대신 **전체를 다** 보여준다
/// (스크롤은 되지만 바깥 `ListView` 한 화면 안에 있다). 대출/반납기록·분실기록
/// 탭까지 보려면 `/library/loans` 로 넘어간다.
class _LoanSection extends ConsumerWidget {
  const _LoanSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final res =
        ref.watch(myLoansProvider).valueOrNull ??
        const ResourceLoading<MyLoans>();

    return res.map(
      loading: (v) => v == null
          ? const Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: Center(child: CircularProgressIndicator()),
              ),
            )
          : _LoanList(my: v),
      data: (v, _, _, _) => _LoanList(my: v),
      error: (e, v, _) => v != null
          ? _LoanList(my: v)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('내 대출', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: ListTile(
                    leading: Icon(
                      Icons.error_outline,
                      color: theme.colorScheme.error,
                    ),
                    title: const Text('대출 내역을 불러오지 못했습니다'),
                    subtitle: Text(
                      '$e',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _LoanList extends StatelessWidget {
  const _LoanList({required this.my});
  final MyLoans my;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text('내 대출', style: theme.textTheme.titleMedium),
            const Spacer(),
            InkWell(
              onTap: () => context.push('/library/loans'),
              child: Text(
                '대출가능 ${my.remaining()}/$undergraduateLoanLimit권',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: my.remaining() == 0
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (my.loans.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.push('/library/loans'),
              child: const ListTile(
                leading: Icon(Icons.menu_book_outlined),
                title: Text('대출 중인 자료가 없습니다'),
                trailing: Icon(Icons.chevron_right),
              ),
            ),
          )
        else
          for (final l in my.loans) LoanTile(loan: l),
      ],
    );
  }
}
