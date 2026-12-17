import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/dorm/dorm_models.dart';
import '../../data/dorm/dorm_repository.dart';
import 'dorm_widgets.dart';

/// 생활관 고장신고.
class GojangPage extends ConsumerWidget {
  const GojangPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(gojangProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('생활관 고장신고')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('$e', textAlign: TextAlign.center),
          ),
        ),
        data: (d) {
          final dorm = d.dorm;
          if (dorm == null || dorm.hosilNm.isEmpty) {
            return const Center(child: Text('배정된 호실이 없습니다.'));
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(gojangProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                DormHeader(dorm),
                if (d.notice.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  NoticeBox(d.notice),
                ],
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _report(context, ref, dorm),
                  icon: const Icon(Icons.build_outlined, size: 18),
                  label: const Text('고장 신고하기'),
                ),
                const SizedBox(height: 24),
                SectionLabel('신고 내역 ${d.records.length}건'),
                if (d.records.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('신고한 내역이 없습니다.')),
                  )
                else
                  for (final r in d.records) _RecordTile(r),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _report(
    BuildContext context,
    WidgetRef ref,
    DormAssignment dorm,
  ) async {
    final content = await showDialog<String>(
      context: context,
      builder: (_) => const _ReportDialog(),
    );
    if (content == null || content.trim().isEmpty) return;
    if (!context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref
          .read(dormRepositoryProvider)
          .submitGojang(dorm: dorm, content: content.trim());
      ref.invalidate(gojangProvider);
      messenger.showSnackBar(const SnackBar(content: Text('신고가 접수되었습니다.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('신고 실패: $e')));
    }
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog();

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('고장 신고'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '고장 내용을 명확하고 간단하게 적어주세요.\n예: 샤워기 물샘, 세면대 파이프 빠짐, 거실 전등 고장',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _c,
            autofocus: true,
            maxLines: 3,
            maxLength: 200,
            decoration: const InputDecoration(
              hintText: '고장 내용',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _c.text),
          child: const Text('접수'),
        ),
      ],
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile(this.r);
  final GojangRecord r;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(r.content),
        subtitle: Text(
          [formatYmd(r.date), if (r.hosilNm.isNotEmpty) r.hosilNm].join(' · '),
        ),
        trailing: r.status.isEmpty
            ? null
            : Chip(
                label: Text(r.status, style: t.textTheme.labelSmall),
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
      ),
    );
  }
}
