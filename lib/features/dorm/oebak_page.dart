import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog/catalog_course.dart' show CodeItem;
import '../../data/dorm/dorm_models.dart';
import '../../data/dorm/dorm_repository.dart';
import 'dorm_widgets.dart';

String _ymd(DateTime d) =>
    '${d.year}${'${d.month}'.padLeft(2, '0')}${'${d.day}'.padLeft(2, '0')}';

/// 생활관 외박신청.
class OebakPage extends ConsumerWidget {
  const OebakPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(oebakProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('생활관 외박신청')),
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
            return const Center(child: Text('관생이 아닙니다.'));
          }
          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(oebakProvider),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                DormHeader(dorm),
                if (dorm.notice.trim().isNotEmpty) ...[
                  const SizedBox(height: 12),
                  NoticeBox(dorm.notice),
                ],
                const SizedBox(height: 16),
                if (!dorm.inPeriod)
                  Text(
                    '입주기간이 아니라 신청할 수 없습니다.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  )
                else
                  FilledButton.icon(
                    onPressed: d.types.isEmpty
                        ? null
                        : () => _apply(context, ref, d.types),
                    icon: const Icon(Icons.night_shelter_outlined, size: 18),
                    label: const Text('외박 신청하기'),
                  ),
                const SizedBox(height: 24),
                SectionLabel('신청 내역 ${d.records.length}건'),
                if (d.records.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('신청한 내역이 없습니다.')),
                  )
                else
                  for (final r in d.records)
                    _RecordTile(r, onCancel: () => _cancel(context, ref, r)),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _cancel(
    BuildContext context,
    WidgetRef ref,
    OebakRecord r,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('외박 신청 취소'),
        content: Text(
          '신청일자 : ${formatYmd(r.sinchDt)}\n'
          '외박기간 : ${r.gigan.isNotEmpty ? r.gigan : '${formatYmd(r.sttDt)} ~ ${formatYmd(r.endDt)}'}\n\n'
          '위 신청내역의 외박을 취소하시겠습니까?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('아니오'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('취소하기'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(dormRepositoryProvider).cancelOebak(r);
      ref.invalidate(oebakProvider);
      messenger.showSnackBar(const SnackBar(content: Text('외박 신청이 취소되었습니다.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('취소 실패: $e')));
    }
  }

  Future<void> _apply(
    BuildContext context,
    WidgetRef ref,
    List<CodeItem> types,
  ) async {
    final form = await showModalBottomSheet<_OebakForm>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => _ApplySheet(types),
    );
    if (form == null || !context.mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(dormRepositoryProvider);
    try {
      if (await repo.oebakConflict(form.sttDt) > 0) {
        messenger.showSnackBar(
          const SnackBar(content: Text('겹치는 신청 내역이 있습니다. 날짜를 확인해 주세요.')),
        );
        return;
      }
      await repo.submitOebak(
        oebakGb: form.gb,
        sttDt: form.sttDt,
        endDt: form.endDt,
        destination: form.destination,
        reason: form.reason,
      );
      ref.invalidate(oebakProvider);
      messenger.showSnackBar(const SnackBar(content: Text('외박 신청이 접수되었습니다.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('신청 실패: $e')));
    }
  }
}

class _OebakForm {
  const _OebakForm({
    required this.gb,
    required this.sttDt,
    required this.endDt,
    required this.destination,
    required this.reason,
  });
  final String gb, sttDt, endDt, destination, reason;
}

class _ApplySheet extends StatefulWidget {
  const _ApplySheet(this.types);
  final List<CodeItem> types;

  @override
  State<_ApplySheet> createState() => _ApplySheetState();
}

class _ApplySheetState extends State<_ApplySheet> {
  late String _gb = widget.types.first.code;
  DateTime _stt = DateTime.now();
  DateTime _end = DateTime.now();
  final _dest = TextEditingController();
  final _reason = TextEditingController();

  @override
  void dispose() {
    _dest.dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: start ? _stt : _end,
      firstDate: now.subtract(const Duration(days: 1)),
      lastDate: now.add(const Duration(days: 180)),
    );
    if (d == null) return;
    setState(() {
      if (start) {
        _stt = d;
        if (_end.isBefore(d)) _end = d;
      } else {
        _end = d;
      }
    });
  }

  bool get _valid =>
      _dest.text.trim().isNotEmpty && _reason.text.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('외박 신청', style: t.textTheme.titleMedium),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            children: [
              for (final c in widget.types)
                ChoiceChip(
                  label: Text(c.name),
                  selected: _gb == c.code,
                  onSelected: (_) => setState(() => _gb = c.code),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _DateField(
                  label: '시작일',
                  date: _stt,
                  onTap: () => _pick(true),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DateField(
                  label: '종료일',
                  date: _end,
                  onTap: () => _pick(false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _dest,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: '행선지',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            onChanged: (_) => setState(() {}),
            maxLines: 2,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: '외박 사유',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _valid
                  ? () => Navigator.pop(
                      context,
                      _OebakForm(
                        gb: _gb,
                        sttDt: _ymd(_stt),
                        endDt: _ymd(_end),
                        destination: _dest.text.trim(),
                        reason: _reason.text.trim(),
                      ),
                    )
                  : null,
              child: const Text('신청'),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.date,
    required this.onTap,
  });
  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        child: Text(formatYmd(_ymd(date))),
      ),
    );
  }
}

class _RecordTile extends StatelessWidget {
  const _RecordTile(this.r, {required this.onCancel});
  final OebakRecord r;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        title: Text(
          r.gigan.isNotEmpty
              ? r.gigan
              : '${formatYmd(r.sttDt)} ~ ${formatYmd(r.endDt)}',
        ),
        subtitle: Text(
          [
            if (r.oebakNm.isNotEmpty) r.oebakNm,
            if (r.destination.isNotEmpty) r.destination,
            if (r.reason.isNotEmpty) r.reason,
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: r.canCancel
            ? TextButton(
                onPressed: onCancel,
                style: TextButton.styleFrom(
                  foregroundColor: t.colorScheme.error,
                  visualDensity: VisualDensity.compact,
                ),
                child: const Text('취소'),
              )
            : (r.approvalNm.isEmpty
                  ? null
                  : Chip(
                      label: Text(r.approvalNm, style: t.textTheme.labelSmall),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    )),
      ),
    );
  }
}
