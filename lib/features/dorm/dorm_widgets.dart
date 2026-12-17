import 'package:flutter/material.dart';

import '../../data/dorm/dorm_models.dart';

/// 내 호실 카드. 고장신고·외박신청 공통.
class DormHeader extends StatelessWidget {
  const DormHeader(this.dorm, {super.key});
  final DormAssignment dorm;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: t.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.bedroom_parent_outlined, color: t.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [
                    dorm.dormNm,
                    if (dorm.hosilNm.isNotEmpty) dorm.hosilNm,
                  ].join(' · '),
                  style: t.textTheme.titleSmall,
                ),
                if (dorm.ipjuSttDt.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    '입주 ${formatYmd(dorm.ipjuSttDt)} ~ ${formatYmd(dorm.ipjuEndDt)}',
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 학교가 내려주는 안내문 그대로.
class NoticeBox extends StatelessWidget {
  const NoticeBox(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: t.colorScheme.secondaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline,
            size: 18,
            color: t.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text.trim().replaceAll(RegExp(r'\n{3,}'), '\n\n'),
              style: t.textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: t.textTheme.labelLarge?.copyWith(
          color: t.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
