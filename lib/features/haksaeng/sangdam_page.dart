import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/haksaeng/haksaeng_models.dart';
import '../../data/haksaeng/haksaeng_repository.dart';
import '../personal/personal_widgets.dart';
import '../../common/term_widgets.dart';

/// 상담신청 (7010701) — 교수 상담.
///
/// 클래스 이름에 `Gyosu` 를 붙인 건 수강 섹션의 `SangdamPage`
/// (수강상담내역조회)와 이름이 겹쳐서다. 알림톡 템플릿 주석도
/// "학생지원-교수상담신청" 이라고 적고 있다.
///
/// 상담영역은 코드 목록이 아니라 **체크박스 7개**이고 최소 하나는 골라야 한다.
/// **온라인상담이면 희망일자·희망시간을 받지 않는다** — 원본이 콤보 인덱스로
/// 거는 조건을 앱은 이름으로 판정한다(순서가 바뀌어도 깨지지 않게).
class GyosuSangdamPage extends ConsumerStatefulWidget {
  const GyosuSangdamPage({super.key});

  @override
  ConsumerState<GyosuSangdamPage> createState() => _SangdamPageState();
}

class _SangdamPageState extends ConsumerState<GyosuSangdamPage> {
  String? _bangbeop;
  String? _insaNo;
  DateTime? _date;
  String? _time;
  final _yeongyeok = <SangdamYeongyeok>{};
  final _contents = TextEditingController();
  bool _busy = false;

  /// 고른 날짜에 고를 수 있는 상담 시간. 날짜를 확정할 때 함께 받아 둔다.
  ///
  /// 자식 위젯이 따로 받아 오면 **부모가 "시간 없음"을 알 수 없어** 신청
  /// 버튼을 잠글 수 없다. 원본도 시간이 없으면 그 자리에서 막으므로
  /// 목록을 여기로 올렸다.
  List<HsCode> _times = const [];
  bool _timesLoading = false;

  @override
  void dispose() {
    _contents.dispose();
    super.dispose();
  }

  String get _dateStr => _date == null
      ? ''
      : '${_date!.year}${_date!.month.toString().padLeft(2, '0')}'
            '${_date!.day.toString().padLeft(2, '0')}';

  /// 원본이 희망일자 변경 시 거는 검사를 그 순서대로 따른다.
  ///
  /// ```
  /// 이전 날짜        → "이전날짜를 입력할 수 없습니다."
  /// 공휴일           → 서버가 준 HYUIL_MSG
  /// 7일 초과         → 서버가 준 DATE_SEVEN
  /// 상담시간 0건     → "YYYY.MM.DD일에 상담 가능한 시간이 없습니다."
  /// ```
  ///
  /// 어느 하나라도 걸리면 날짜를 확정하지 않는다(원본의 `preventDefault`).
  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      // 원본: "이전날짜를 입력할 수 없습니다." — 아예 고를 수 없게 한다.
      firstDate: today,
      // 7일 초과는 서버가 막지만, 달력에서도 범위를 좁혀 헛걸음을 줄인다.
      lastDate: today.add(const Duration(days: 7)),
    );
    if (d == null) return;

    final ymd =
        '${d.year}${d.month.toString().padLeft(2, '0')}'
        '${d.day.toString().padLeft(2, '0')}';

    setState(() {
      _timesLoading = true;
      _times = const [];
      _time = null;
    });
    try {
      final repo = ref.read(haksaengRepositoryProvider);
      // 원본도 두 조회를 함께 던지고 결과로 판정한다.
      final (check, times) = await (
        repo.sangdamDateCheck(ymd),
        repo.sangdamTimes(
          insaNo: _insaNo ?? '',
          sangdamDt: ymd,
          year: ymd.substring(0, 4),
        ),
      ).wait;
      if (!mounted) return;

      // 공휴일 → 7일 초과 순서로, 서버가 준 문구를 그대로 띄운다.
      final blocked = check?.blockReason;
      if (blocked != null) {
        _toast(blocked);
        setState(() => _timesLoading = false);
        return;
      }
      if (times.isEmpty) {
        _toast(
          '${ymd.substring(0, 4)}.${ymd.substring(4, 6)}.${ymd.substring(6)}'
          '일에 상담 가능한 시간이 없습니다.',
        );
        setState(() {
          _timesLoading = false;
          _date = d; // 날짜는 보여 주되 시간이 없으니 신청은 잠긴다.
        });
        return;
      }
      setState(() {
        _timesLoading = false;
        _date = d;
        _times = times;
      });
    } catch (e) {
      if (!mounted) return;
      _toast('$e');
      setState(() => _timesLoading = false);
    }
  }

  Future<void> _apply(SangdamScreen d) async {
    final online = _bangbeop != null && d.isOnline(_bangbeop!);
    // 원본 alert() 순서 그대로.
    if ((_bangbeop ?? '').isEmpty) {
      _toast('필수 값이 입력되지 않았습니다.\n컬럼:상담방법');
      return;
    }
    if ((_insaNo ?? '').isEmpty) {
      _toast('필수 값이 입력되지 않았습니다.\n컬럼:상담교수');
      return;
    }
    if (!online && _dateStr.isEmpty) {
      _toast('필수 값이 입력되지 않았습니다.\n컬럼:희망일자');
      return;
    }
    if (!online && (_time ?? '').isEmpty) {
      _toast('필수 값이 입력되지 않았습니다.\n컬럼:희망시간');
      return;
    }
    if (_yeongyeok.isEmpty) {
      _toast('필수 값이 입력되지 않았습니다.\n컬럼:상담영역');
      return;
    }
    if (_contents.text.trim().isEmpty) {
      _toast('필수 값이 입력되지 않았습니다.\n컬럼:상담신청내용');
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('상담 신청'),
        content: const Text('상담신청 하시겠습니까?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('아니오'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('신청하기'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    await _run(
      () => ref
          .read(haksaengRepositoryProvider)
          .applySangdam(
            bangbeopGb: _bangbeop!,
            insaNo: _insaNo!,
            sangdamDt: online ? '' : _dateStr,
            sangdamTime: online ? '' : (_time ?? ''),
            yeongyeok: _yeongyeok,
            contents: _contents.text.trim(),
          ),
      '상담신청이 완료되었습니다.',
      reset: true,
    );
  }

  Future<void> _cancel(SangdamRequest r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('상담 신청 취소'),
        content: Text('${r.gyosuNm} 교수님 상담신청을 취소하시겠습니까?'),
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
    if (ok != true) return;
    await _run(
      () => ref.read(haksaengRepositoryProvider).cancelSangdam(r),
      '상담신청이 취소되었습니다.',
    );
  }

  Future<void> _run(
    Future<void> Function() action,
    String done, {
    bool reset = false,
  }) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      _toast(done);
      if (reset) {
        setState(() {
          _bangbeop = null;
          _insaNo = null;
          _date = null;
          _time = null;
          _yeongyeok.clear();
          _contents.clear();
        });
      }
      ref.invalidate(sangdamProvider);
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// 희망시간. 목록은 날짜를 고를 때 이미 받아 뒀다.
  Widget _timeField() {
    if (_timesLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: LinearProgressIndicator(),
      );
    }
    if ((_insaNo ?? '').isEmpty || _date == null) {
      return const Padding(
        padding: EdgeInsets.only(top: 6),
        child: InfoRow('희망시간', '상담교수와 희망일자를 먼저 고르세요'),
      );
    }
    if (_times.isEmpty) {
      return const Padding(
        padding: EdgeInsets.only(top: 6),
        child: InfoRow('희망시간', '이 날짜에 상담 가능한 시간이 없습니다'),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: DropdownButtonFormField<String>(
        initialValue: _times.any((t) => t.code == _time) ? _time : null,
        decoration: const InputDecoration(
          labelText: '희망시간',
          border: OutlineInputBorder(),
          isDense: true,
        ),
        items: [
          for (final t in _times)
            DropdownMenuItem(value: t.code, child: Text(t.name)),
        ],
        onChanged: _busy ? null : (v) => setState(() => _time = v),
      ),
    );
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('상담신청')),
      body: AsyncTabBody(
        value: ref.watch(sangdamProvider),
        onRefresh: () async => ref.invalidate(sangdamProvider),
        builder: (d) {
          final online = _bangbeop != null && d.isOnline(_bangbeop!);
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (!d.enrolled)
                Container(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: t.colorScheme.error.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '재학생만이 상담 신청할 수 있습니다.',
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.error,
                    ),
                  ),
                ),

              // ── 신청 내역
              if (d.requests.isEmpty)
                const InfoCard(
                  title: '상담 내역',
                  children: [InfoRow('안내', '신청한 상담이 없습니다')],
                )
              else
                for (final r in d.requests)
                  InfoCard(
                    title: '${r.gyosuNm} 교수',
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (r.jinhaengNm.isNotEmpty) SjTag(r.jinhaengNm),
                        TextButton(
                          onPressed: _busy ? null : () => _cancel(r),
                          child: const Text('취소'),
                        ),
                      ],
                    ),
                    children: [
                      InfoRow('상담방법', r.bangbeopNm),
                      InfoRow('희망일자', r.sangdamDt),
                      InfoRow('희망시간', r.sangdamTime),
                      InfoRow(
                        '상담영역',
                        r.yeongyeok.map((y) => y.label).join(', '),
                      ),
                      InfoRow('신청내용', r.contents),
                    ],
                  ),

              // ── 신청 폼
              Card(
                margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '상담 신청',
                        style: t.textTheme.titleSmall?.copyWith(
                          color: t.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _bangbeop,
                        decoration: const InputDecoration(
                          labelText: '상담방법',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final b in d.bangbeopList)
                            DropdownMenuItem(
                              value: b.code,
                              child: Text(b.name),
                            ),
                        ],
                        onChanged: _busy
                            ? null
                            : (v) => setState(() => _bangbeop = v),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        initialValue: _insaNo,
                        decoration: const InputDecoration(
                          labelText: '상담교수',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final g in d.gyosuList)
                            DropdownMenuItem(
                              value: g.code,
                              child: Text(g.name),
                            ),
                        ],
                        // 상담 가능 시간은 교수마다 다르므로 날짜부터 다시 고른다.
                        onChanged: _busy
                            ? null
                            : (v) => setState(() {
                                _insaNo = v;
                                _date = null;
                                _time = null;
                                _times = const [];
                              }),
                      ),

                      // 온라인상담은 일자·시간을 받지 않는다.
                      if (!online) ...[
                        const SizedBox(height: 4),
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.event),
                          title: const Text('희망일자'),
                          trailing: Text(
                            _date == null
                                ? '선택'
                                : '${_date!.year}-${_date!.month.toString().padLeft(2, '0')}'
                                      '-${_date!.day.toString().padLeft(2, '0')}',
                            style: t.textTheme.bodyLarge,
                          ),
                          onTap: _busy ? null : _pickDate,
                        ),
                        _timeField(),
                      ],

                      const SizedBox(height: 10),
                      Text(
                        '상담영역 (하나 이상)',
                        style: t.textTheme.labelMedium?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final y in SangdamYeongyeok.values)
                            FilterChip(
                              label: Text(y.label),
                              selected: _yeongyeok.contains(y),
                              onSelected: _busy
                                  ? null
                                  : (on) => setState(() {
                                      if (on) {
                                        _yeongyeok.add(y);
                                      } else {
                                        _yeongyeok.remove(y);
                                      }
                                    }),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _contents,
                        maxLines: 4,
                        enabled: !_busy,
                        decoration: const InputDecoration(
                          labelText: '상담신청내용',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          // 온라인상담이 아닌데 고를 시간이 없으면 원본도
                          // 다음으로 넘어가지 못한다 — 버튼을 잠근다.
                          onPressed:
                              (_busy ||
                                  !d.enrolled ||
                                  (!online && _times.isEmpty))
                              ? null
                              : () => _apply(d),
                          child: Text(
                            (!online && _date != null && _times.isEmpty)
                                ? '상담 가능한 시간이 없습니다'
                                : '신청하기',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
