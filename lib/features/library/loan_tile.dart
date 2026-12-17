import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/library/library_models.dart';
import '../../data/library/library_repository.dart';

/// 대출 한 건 카드. 도서관 홈(전체 목록)과 대출 조회 화면이 같이 쓴다.
///
/// 연장 가능한 항목은 버튼이 실제로 `Renew.json` 을 부른다(2026-09-21 실계정
/// 검증됨,.
class LoanTile extends ConsumerStatefulWidget {
  const LoanTile({super.key, required this.loan});
  final Loan loan;

  @override
  ConsumerState<LoanTile> createState() => _LoanTileState();
}

class _LoanTileState extends ConsumerState<LoanTile> {
  bool _busy = false;

  Future<void> _renew() async {
    final loan = widget.loan;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('대출 연장'),
        content: Text('"${loan.title}"\n을(를) 연장할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('연장'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _busy = true);
    try {
      final result = await ref.read(libraryRepositoryProvider).renew(loan);
      ref.invalidate(myLoansProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('연장 요청 실패: $e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final loan = widget.loan;
    final days = loan.daysLeft;
    final danger = loan.overdue || (days != null && days <= 2);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: loan.cid.isEmpty
            ? null
            : () => context.push('/library/book/${loan.cid}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(loan.title, style: theme.textTheme.titleSmall),
              if (loan.callNo.isNotEmpty) ...[
                const SizedBox(height: 3),
                Text(
                  loan.callNo,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    danger
                        ? Icons.error_outline
                        : Icons.event_available_outlined,
                    size: 16,
                    color: danger
                        ? theme.colorScheme.error
                        : theme.colorScheme.primary,
                  ),
                  const SizedBox(width: 6),
                  Text('${loan.dueDate}까지', style: theme.textTheme.bodyMedium),
                  if (days != null) ...[
                    const SizedBox(width: 8),
                    Text(
                      fmtDueLabel(days),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: danger
                            ? theme.colorScheme.error
                            : theme.colorScheme.primary,
                      ),
                    ),
                  ],
                  const Spacer(),
                  if (loan.canRenew)
                    SizedBox(
                      height: 30,
                      child: _busy
                          ? const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8),
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              ),
                            )
                          : OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: _renew,
                              child: const Text('연장'),
                            ),
                    )
                  else
                    Flexible(
                      child: Text(
                        loan.renewNote.isEmpty ? '연장 불가' : loan.renewNote,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '대출 ${loan.loanDate} · ${loan.location}'
                '${loan.renewInfo.isEmpty ? '' : ' · 연장/연체 ${loan.renewInfo}'}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
