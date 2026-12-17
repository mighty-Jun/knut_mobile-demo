import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/library/library_models.dart';
import '../../data/library/library_repository.dart';
import '../personal/personal_widgets.dart';

/// 자료 상세 — 서지사항 + 소장 사본.
///
/// 학생이 실제로 필요한 것은 **청구기호와 대출가능 여부**다. 그 둘을 맨 위에 둔다.
class BookDetailPage extends ConsumerWidget {
  const BookDetailPage({super.key, required this.cid});

  final String cid;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(bookDetailProvider(cid));
    return Scaffold(
      appBar: AppBar(title: const Text('자료 상세')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text('$e', textAlign: TextAlign.center),
          ),
        ),
        data: (d) => RefreshIndicator(
          onRefresh: () async => ref.invalidate(bookDetailProvider(cid)),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Text(
                d.title.isEmpty ? '제목 없음' : d.title,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              _Holdings(holdings: d.holdings),
              const SizedBox(height: 12),
              InfoCard(
                title: '서지사항',
                children: [
                  for (final f in d.fields) InfoRow(f.label, f.value),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Holdings extends StatelessWidget {
  const _Holdings({required this.holdings});
  final List<Holding> holdings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (holdings.isEmpty) {
      return const InfoCard(
        title: '소장 정보',
        children: [EmptyNote('소장 사본 정보가 없습니다. 전자자료일 수 있습니다.')],
      );
    }
    return InfoCard(
      title: '소장 정보',
      children: [
        for (final h in holdings)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        h.callNo.isEmpty ? '(청구기호 없음)' : h.callNo,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      h.status,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: h.available
                            ? theme.colorScheme.primary
                            : theme.colorScheme.error,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    if (h.location.isNotEmpty) h.location,
                    if (h.regNo.isNotEmpty) h.regNo,
                    if (h.dueDate.isNotEmpty) '반납 ${h.dueDate}',
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
