import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/janghak/janghak_models.dart';
import '../../data/janghak/janghak_repository.dart';
import '../personal/personal_widgets.dart';
import '../../common/term_widgets.dart';

/// 교내근로일지작성 (7010303).
///
/// 학기 아래 **근로 연월**을 한 번 더 고른다. 원본 메뉴와 달리 배정이 없어도
/// 화면은 열고, 입력 버튼만 숨긴다 — 원본은 아예 메뉴를 닫아 버려서
/// 왜 못 쓰는지 알 수 없다.
class GeunroIljiPage extends StatelessWidget {
  const GeunroIljiPage({super.key});

  @override
  Widget build(BuildContext context) => TermScaffold(
    title: '교내근로일지작성',
    builder: (term) => _Body(term: term),
  );
}

class _Body extends ConsumerStatefulWidget {
  const _Body({required this.term});
  final String term;

  @override
  ConsumerState<_Body> createState() => _BodyState();
}

class _BodyState extends ConsumerState<_Body> {
  String? _wol;
  bool _busy = false;

  (String, String) get _yh {
    final p = widget.term.split('-');
    return (p[0], p[1]);
  }

  @override
  Widget build(BuildContext context) {
    final months = ref.watch(iljiMonthsProvider(widget.term));
    return months.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('$e')),
      data: (list) {
        if (list.isEmpty) {
          return const EmptyNote('해당 학기의 근로 연월이 없습니다');
        }
        // 지금 달이 목록에 있으면 그것부터, 없으면 첫 달.
        final now = DateTime.now();
        final nowCode =
            '${now.year}${now.month.toString().padLeft(2, '0')}';
        final wol =
            _wol ??
            (list.any((w) => w.code == nowCode) ? nowCode : list.first.code);
        return Column(
          children: [
            _MonthBar(
              months: list,
              value: wol,
              onChanged: (v) => setState(() => _wol = v),
            ),
            Expanded(child: _Entries(term: widget.term, wol: wol, host: this)),
          ],
        );
      },
    );
  }

  /// 일지 한 건 입력/수정. 통과 순서는 원본과 같다 —
  /// 형식 검사(앱) → 수업시간·공휴일 검사(서버) → 저장.
  Future<void> _edit(
    IljiScreen d,
    String wol, {
    IljiEntry? existing,
  }) async {
    final baejeong = d.baejeong;
    if (baejeong == null) return;

    final form = await showModalBottomSheet<_IljiForm>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: _IljiSheet(wol: wol, existing: existing),
      ),
    );
    if (form == null) return;

    final (y, h) = _yh;
    setState(() => _busy = true);
    try {
      final repo = ref.read(janghakRepositoryProvider);
      final conflict = await repo.checkIljiConflict(
        year: y,
        hakgi: h,
        baejeong: baejeong,
        geunroDt: form.date,
        sttTime: form.stt,
        endTime: form.end,
        rid: '${existing?.raw['RID'] ?? ''}',
      );
      if (conflict != null) {
        if (mounted) _toast(conflict);
        return;
      }
      await repo.saveIlji(
        year: y,
        hakgi: h,
        geunroWol: wol,
        baejeong: baejeong,
        geunroDt: form.date,
        sttTime: form.stt,
        endTime: form.end,
        naeyong: form.naeyong,
        existing: existing?.raw,
      );
      if (!mounted) return;
      _toast('근로일지를 저장했습니다');
      ref.invalidate(iljiProvider('${widget.term}|$wol'));
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(IljiEntry e, String wol) async {
    final blocked = e.deleteBlockReason;
    if (blocked != null) {
      _toast(blocked);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('근로일지 삭제'),
        content: Text('${e.date} ${e.sttTime}~${e.endTime} 내역을 삭제하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('아니오'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제하기'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    final (y, h) = _yh;
    setState(() => _busy = true);
    try {
      await ref
          .read(janghakRepositoryProvider)
          .deleteIlji(e, year: y, hakgi: h, geunroWol: wol);
      if (!mounted) return;
      _toast('삭제했습니다');
      ref.invalidate(iljiProvider('${widget.term}|$wol'));
    } catch (err) {
      if (mounted) _toast('$err');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String msg) => ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(msg)));
}

class _MonthBar extends StatelessWidget {
  const _MonthBar({
    required this.months,
    required this.value,
    required this.onChanged,
  });

  final List<GeunroWol> months;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        children: [
          for (final m in months)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(m.name),
                selected: m.code == value,
                onSelected: (_) => onChanged(m.code),
              ),
            ),
        ],
      ),
    );
  }
}

class _Entries extends ConsumerWidget {
  const _Entries({required this.term, required this.wol, required this.host});

  final String term;
  final String wol;
  final _BodyState host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = '$term|$wol';
    final t = Theme.of(context);
    return AsyncTabBody(
      value: ref.watch(iljiProvider(key)),
      onRefresh: () async => ref.invalidate(iljiProvider(key)),
      builder: (d) => Stack(
        children: [
          ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              if (d.notice.isNotEmpty)
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Text(d.notice, style: t.textTheme.bodySmall),
                  ),
                ),

              if (d.baejeong case final b?)
                InfoCard(
                  title: '근로 배정',
                  children: [
                    InfoRow('근로부서', b.buseoNm),
                    InfoRow('근로장학', b.janghakNm),
                  ],
                )
              else
                const InfoCard(
                  title: '근로 배정',
                  children: [
                    InfoRow(
                      '안내',
                      '이 달에 배정된 교내 근로가 없습니다. '
                          '교내근로 장학생으로 선발된 경우에만 일지를 작성할 수 있습니다.',
                    ),
                  ],
                ),

              if (d.entries.isEmpty)
                const EmptyNote('작성한 근로일지가 없습니다')
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '근로일지 (${d.entries.length})',
                          style: t.textTheme.titleSmall,
                        ),
                      ),
                      Text(
                        '합계 ${_hours(d.totalHours)}시간',
                        style: t.textTheme.labelLarge?.copyWith(
                          color: t.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                for (final e in d.entries)
                  _EntryTile(
                    entry: e,
                    onEdit: e.confirmed || !e.updatable
                        ? null
                        : () => host._edit(d, wol, existing: e),
                    onDelete: () => host._delete(e, wol),
                  ),
              ],
            ],
          ),
          if (d.canWrite)
            Positioned(
              right: 16,
              bottom: 16,
              child: FloatingActionButton.extended(
                onPressed: host._busy ? null : () => host._edit(d, wol),
                icon: const Icon(Icons.add),
                label: const Text('일지 작성'),
              ),
            ),
        ],
      ),
    );
  }
}

class _EntryTile extends StatelessWidget {
  const _EntryTile({
    required this.entry,
    required this.onEdit,
    required this.onDelete,
  });

  final IljiEntry entry;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final e = entry;
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${e.date}  ${e.sttTime} ~ ${e.endTime}',
                    style: t.textTheme.titleSmall,
                  ),
                ),
                Text(
                  '${_hours(e.hours)}시간',
                  style: t.textTheme.labelLarge?.copyWith(
                    color: t.colorScheme.primary,
                  ),
                ),
              ],
            ),
            if (e.naeyong.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(e.naeyong, style: t.textTheme.bodyMedium),
            ],
            const SizedBox(height: 6),
            Row(
              children: [
                if (e.confirmed)
                  const SjTag('확인완료')
                else
                  const SjTag('미확인', muted: true),
                const Spacer(),
                if (onEdit != null)
                  TextButton(onPressed: onEdit, child: const Text('수정')),
                if (!e.confirmed && e.updatable)
                  TextButton(onPressed: onDelete, child: const Text('삭제')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// `5.0` → `5`, `5.5` → `5.5`.
String _hours(double v) =>
    v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

class _IljiForm {
  const _IljiForm({
    required this.date,
    required this.stt,
    required this.end,
    required this.naeyong,
  });

  /// `YYYYMMDD`.
  final String date;

  /// `HHmm`.
  final String stt;
  final String end;
  final String naeyong;
}

/// 일지 입력 시트. 형식 검사는 [validateIlji] 가 원본 `alert()` 그대로 한다.
class _IljiSheet extends StatefulWidget {
  const _IljiSheet({required this.wol, this.existing});

  /// `202609`.
  final String wol;
  final IljiEntry? existing;

  @override
  State<_IljiSheet> createState() => _IljiSheetState();
}

class _IljiSheetState extends State<_IljiSheet> {
  late DateTime _date;
  late TimeOfDay _stt;
  late TimeOfDay _end;
  late final TextEditingController _naeyong;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final year = int.tryParse(widget.wol.substring(0, 4)) ?? DateTime.now().year;
    final month = int.tryParse(widget.wol.substring(4)) ?? DateTime.now().month;
    final raw = '${e?.raw['GEUNRO_DT'] ?? ''}';
    _date = raw.length == 8
        ? DateTime(
            int.parse(raw.substring(0, 4)),
            int.parse(raw.substring(4, 6)),
            int.parse(raw.substring(6)),
          )
        : _defaultDay(year, month);
    _stt = _parse(e?.sttTime) ?? const TimeOfDay(hour: 9, minute: 0);
    _end = _parse(e?.endTime) ?? const TimeOfDay(hour: 11, minute: 0);
    _naeyong = TextEditingController(text: e?.naeyong ?? '');
  }

  /// 고른 달이 이번 달이면 오늘, 아니면 그 달 1일.
  DateTime _defaultDay(int year, int month) {
    final now = DateTime.now();
    if (now.year == year && now.month == month) {
      return DateTime(now.year, now.month, now.day);
    }
    return DateTime(year, month, 1);
  }

  TimeOfDay? _parse(String? hhmm) {
    if (hhmm == null || hhmm.length != 5) return null;
    final h = int.tryParse(hhmm.substring(0, 2));
    final m = int.tryParse(hhmm.substring(3));
    return (h == null || m == null) ? null : TimeOfDay(hour: h, minute: m);
  }

  @override
  void dispose() {
    _naeyong.dispose();
    super.dispose();
  }

  String get _sttStr => _fmt(_stt);
  String get _endStr => _fmt(_end);
  String _fmt(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}${t.minute.toString().padLeft(2, '0')}';

  Future<void> _pickDate() async {
    final year = int.parse(widget.wol.substring(0, 4));
    final month = int.parse(widget.wol.substring(4));
    final first = DateTime(year, month, 1);
    final last = DateTime(year, month + 1, 0);
    final d = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(first) || _date.isAfter(last) ? first : _date,
      firstDate: first,
      lastDate: last,
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime(bool start) async {
    final t = await showTimePicker(
      context: context,
      initialTime: start ? _stt : _end,
      // 30분 단위 규칙 때문에 다이얼보다 입력 모드가 덜 헷갈린다.
      initialEntryMode: TimePickerEntryMode.input,
    );
    if (t == null) return;
    setState(() => start ? _stt = t : _end = t);
  }

  void _submit() {
    final err = validateIlji(_sttStr, _endStr);
    if (err != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    if (!iljiEditable(_date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('현재일 기준 5일 이내의 자료만 입력 가능합니다.')),
      );
      return;
    }
    final d =
        '${_date.year}${_date.month.toString().padLeft(2, '0')}'
        '${_date.day.toString().padLeft(2, '0')}';
    Navigator.pop(
      context,
      _IljiForm(
        date: d,
        stt: _sttStr,
        end: _endStr,
        naeyong: _naeyong.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final hours = iljiHours(_sttStr, _endStr);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.existing == null ? '근로일지 작성' : '근로일지 수정',
            style: t.textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            '30분 단위로만 입력할 수 있고, 점심시간(12:00~13:00)은 근로시간에서 빠집니다.',
            style: t.textTheme.bodySmall?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.event),
            title: const Text('근로일자'),
            trailing: Text(
              '${_date.year}-${_date.month.toString().padLeft(2, '0')}'
              '-${_date.day.toString().padLeft(2, '0')}',
              style: t.textTheme.bodyLarge,
            ),
            onTap: _pickDate,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule),
            title: const Text('시작시간'),
            trailing: Text(_stt.format(context), style: t.textTheme.bodyLarge),
            onTap: () => _pickTime(true),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule_outlined),
            title: const Text('종료시간'),
            trailing: Text(_end.format(context), style: t.textTheme.bodyLarge),
            onTap: () => _pickTime(false),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 8),
            child: Text(
              '근로시간 ${_hours(hours)}시간',
              style: t.textTheme.labelLarge?.copyWith(
                color: t.colorScheme.primary,
              ),
            ),
          ),
          TextField(
            controller: _naeyong,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: '근로내용',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: _submit, child: const Text('저장')),
          ),
        ],
      ),
    );
  }
}
