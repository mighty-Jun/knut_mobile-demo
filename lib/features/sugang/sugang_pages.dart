import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/sugang/sugang_models.dart';
import '../../data/sugang/sugang_repository.dart';
import '../personal/personal_widgets.dart';

/// 학기를 고르는 화면들의 공통 껍데기.
///
/// 수강 쪽은 전부 `YEAR`/`HAKGI` 를 받는 조회라 연도·학기 선택이 필요하다.
/// 앱바에 드롭다운 하나를 두고 `YYYY-H` 문자열로 provider 에 넘긴다.
class _TermScaffold extends ConsumerStatefulWidget {
  const _TermScaffold({required this.title, required this.builder});

  final String title;
  final Widget Function(String term) builder;

  @override
  ConsumerState<_TermScaffold> createState() => _TermScaffoldState();
}

class _TermScaffoldState extends ConsumerState<_TermScaffold> {
  late String _term;

  @override
  void initState() {
    super.initState();
    final (y, h) = SugangRepository.currentTerm();
    _term = '$y-$h';
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final terms = <String>[
      for (var y = now.year; y >= now.year - 6; y--)
        for (final h in ['2', '1']) '$y-$h',
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _term,
                onChanged: (v) => setState(() => _term = v!),
                items: [
                  for (final t in terms)
                    DropdownMenuItem(
                      value: t,
                      child: Text('${t.split('-')[0]} ${t.split('-')[1]}학기'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: widget.builder(_term),
    );
  }
}

// ───────────────────────── 수강상담내역조회 (7010210) ─────────────────────────

class SangdamPage extends StatelessWidget {
  const SangdamPage({super.key});

  @override
  Widget build(BuildContext context) => _TermScaffold(
    title: '수강상담내역조회',
    builder: (term) => _SangdamBody(term: term),
  );
}

class _SangdamBody extends ConsumerWidget {
  const _SangdamBody({required this.term});
  final String term;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncTabBody(
      value: ref.watch(sangdamProvider(term)),
      onRefresh: () async => ref.invalidate(sangdamProvider(term)),
      builder: (r) {
        if (r == null) return const EmptyNote('해당 학기 상담 내역이 없습니다');
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            InfoCard(
              title: '상담 대상',
              children: [
                InfoRow('이름', r.name),
                InfoRow('학과', r.hakgwa),
                InfoRow('학년', r.haknyeon.isEmpty ? '' : '${r.haknyeon}학년'),
                InfoRow('학적 상태', r.hakjeokSt),
                InfoRow('수강신청', r.sugangYn),
                InfoRow('상담일', r.date),
              ],
            ),
            if (r.contents.isEmpty)
              const EmptyNote('상담 내용이 기록되어 있지 않습니다')
            else
              Card(
                margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '상담 내용',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SelectableText(
                        r.contents,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ───────────────────────── 수강가능학점조회 (7010215) ─────────────────────────

class SugangLimitPage extends StatelessWidget {
  const SugangLimitPage({super.key});

  @override
  Widget build(BuildContext context) => _TermScaffold(
    title: '수강가능학점조회',
    builder: (term) => _LimitBody(term: term),
  );
}

class _LimitBody extends ConsumerWidget {
  const _LimitBody({required this.term});
  final String term;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncTabBody(
      value: ref.watch(sugangLimitProvider(term)),
      onRefresh: () async => ref.invalidate(sugangLimitProvider(term)),
      builder: (d) {
        final l = d.limit;
        if (l == null) return const EmptyNote('해당 학기 정보가 없습니다');
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            InfoCard(
              title: '이번 학기',
              children: [
                // 서버가 "19 / 20"(신청/한도)처럼 조합해 준다. 다시 계산하지 않는다.
                InfoRow('신청 / 한도', l.hakgiText, emphasize: true),
                InfoRow(
                  '이월 학점',
                  l.iwolHakjeom == 0 ? '' : '${l.iwolHakjeom}학점',
                ),
                InfoRow(
                  '직전 학기 수강',
                  l.jikjeonHakjeom == 0 ? '' : '${l.jikjeonHakjeom}학점',
                ),
                if (l.warned) const InfoRow('학사경고', '해당'),
              ],
            ),
            InfoCard(
              title: '연간',
              children: [
                InfoRow('이수 / 한도', l.yearText, emphasize: true),
                InfoRow(
                  '졸업 학점',
                  l.joleopHakjeom == 0 ? '' : '${l.joleopHakjeom}학점',
                ),
              ],
            ),
            InfoCard(
              title: '원격 강의 상한',
              children: [
                InfoRow('OCU 이번 학기', l.ocuHakgi),
                InfoRow('OCU 누계', l.ocuTotal),
                InfoRow('K-MOOC 이번 학기', l.kmoocHakgi),
                InfoRow('K-MOOC 누계', l.kmoocTotal),
              ],
            ),
            if (d.notice.isNotEmpty)
              Card(
                margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '안내',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        d.notice,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ───────────────────────────── 휴보강조회 (7010218) ─────────────────────────────

class HyubogangPage extends StatelessWidget {
  const HyubogangPage({super.key});

  @override
  Widget build(BuildContext context) => _TermScaffold(
    title: '휴보강조회',
    builder: (term) => _HyubogangBody(term: term),
  );
}

class _HyubogangBody extends ConsumerWidget {
  const _HyubogangBody({required this.term});
  final String term;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AsyncTabBody(
      value: ref.watch(hyubogangProvider(term)),
      onRefresh: () async => ref.invalidate(hyubogangProvider(term)),
      builder: (list) {
        if (list.isEmpty) return const EmptyNote('해당 학기 휴보강 내역이 없습니다');
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            for (final h in list)
              InfoCard(
                title: h.gwamokNm,
                trailing: h.hasBogang
                    ? const _Tag('보강 지정')
                    : const _Tag('보강 미지정', danger: true),
                children: [
                  InfoRow('담당', h.gyosuNm),
                  const SubHeading('휴강'),
                  InfoRow(
                    '일시',
                    [
                      h.hyugangDate,
                      h.hyugangYoil,
                      if (h.hyugangGyosi.isNotEmpty) '${h.hyugangGyosi}교시',
                    ].where((e) => e.isNotEmpty).join(' · '),
                  ),
                  InfoRow('주차', h.hyugangJucha),
                  const SubHeading('보강'),
                  InfoRow(
                    '일시',
                    [
                      h.bogangDate,
                      h.bogangYoil,
                      if (h.bogangGyosi.isNotEmpty) '${h.bogangGyosi}교시',
                    ].where((e) => e.isNotEmpty).join(' · '),
                  ),
                  InfoRow('주차', h.bogangJucha),
                  InfoRow('장소', h.hosil),
                  InfoRow('담당', h.bogangGyosu),
                ],
              ),
          ],
        );
      },
    );
  }
}

// ───────────────────────── 수강철회신청 (7010211) ─────────────────────────

class CheolhoePage extends StatelessWidget {
  const CheolhoePage({super.key});

  @override
  Widget build(BuildContext context) => _TermScaffold(
    title: '수강철회신청',
    builder: (term) => _CheolhoeBody(term: term),
  );
}

class _CheolhoeBody extends ConsumerStatefulWidget {
  const _CheolhoeBody({required this.term});
  final String term;

  @override
  ConsumerState<_CheolhoeBody> createState() => _CheolhoeBodyState();
}

class _CheolhoeBodyState extends ConsumerState<_CheolhoeBody> {
  bool _busy = false;

  /// 원본이 신청 버튼에서 막는 조건.
  ///  - 이미 3과목 철회했으면 불가
  ///  - 철회 후 남는 과목이 1개 이상이어야 함
  ///  - 신청 기간이어야 함
  String? _blocked(List<CheolhoeCourse> courses, CheolhoeCourse c) {
    if (!c.periodOpen) return '수강철회 신청기간이 아닙니다.';
    if (c.cheolhoeCnt >= 3) return '수강철회는 3과목 이상 불가합니다.';
    if (courses.length <= 1) {
      return '수강철회 후 수강하는 교과목은 1개 이상이어야 합니다.';
    }
    return null;
  }

  Future<void> _apply(List<CheolhoeCourse> courses, CheolhoeCourse c) async {
    final err = _blocked(courses, c);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('수강철회 신청'),
        content: Text(
          '${c.gwamokNm} (${c.hakjeom}학점) 수강과목 철회를 신청합니다.\n\n'
          '승인 전까지는 이 화면에서 취소할 수 있습니다.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('신청'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(
      () => ref.read(sugangRepositoryProvider).applyCheolhoe(c),
      '수강철회를 신청했습니다',
    );
  }

  Future<void> _cancel(CheolhoeRequest r) async {
    if (r.approved) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('승인된 자료입니다.')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('철회 취소'),
        content: Text('${r.gwamokNm} 수강과목 철회를 취소하시겠습니까?'),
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
    final (y, h) = splitTerm(widget.term);
    await _run(
      () => ref.read(sugangRepositoryProvider).cancelCheolhoe(r, y, h),
      '철회 신청을 취소했습니다',
    );
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(done)));
      ref.invalidate(cheolhoeProvider(widget.term));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AsyncTabBody(
      value: ref.watch(cheolhoeProvider(widget.term)),
      onRefresh: () async => ref.invalidate(cheolhoeProvider(widget.term)),
      builder: (d) {
        if (d.courses.isEmpty && d.requests.isEmpty) {
          return const EmptyNote('해당 학기 수강 내역이 없습니다');
        }
        final open = d.courses.any((c) => c.periodOpen);
        final used = d.courses.isEmpty ? 0 : d.courses.first.cheolhoeCnt;
        return ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  Icon(
                    open ? Icons.event_available : Icons.event_busy,
                    size: 16,
                    color: open
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      open
                          ? '수강철회 신청 기간입니다 · 철회 $used / 3과목'
                          : '수강철회 신청기간이 아닙니다 · 철회 $used / 3과목',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: open
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (d.requests.isNotEmpty) ...[
              _Header('철회 신청 ${d.requests.length}건'),
              for (final r in d.requests)
                InfoCard(
                  title: r.gwamokNm,
                  trailing: _Tag(
                    r.seunginNm.isEmpty ? '신청' : r.seunginNm,
                    danger: r.approved,
                  ),
                  children: [
                    InfoRow('이수구분', r.isuNm),
                    InfoRow('학점', '${r.hakjeom}학점'),
                    InfoRow('담당', r.gyosuNm),
                    InfoRow('신청일', r.sinchDate),
                    if (!r.approved)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: _busy ? null : () => _cancel(r),
                          child: const Text('철회 취소'),
                        ),
                      ),
                  ],
                ),
            ],
            _Header('수강 과목 ${d.courses.length}건'),
            for (final c in d.courses)
              InfoCard(
                title: c.gwamokNm,
                trailing: TextButton(
                  onPressed: (_busy || _blocked(d.courses, c) != null)
                      ? null
                      : () => _apply(d.courses, c),
                  child: const Text('철회'),
                ),
                children: [
                  InfoRow('이수구분', c.isuNm),
                  InfoRow('학점', '${c.hakjeom}학점'),
                  InfoRow('분반', '${c.bunban}'),
                  InfoRow('개설학과', c.hakgwaNm),
                  InfoRow('담당', c.gyosuNm),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.labelLarge),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.danger = false});
  final String text;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = danger ? t.colorScheme.error : t.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(text, style: t.textTheme.labelSmall?.copyWith(color: c)),
    );
  }
}
