import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/haksaeng/haksaeng_repository.dart';
import '../personal/personal_widgets.dart';
import '../../common/term_widgets.dart';

/// 카드학생증신청 및 개인정보 동의 (7010707).
///
/// 동의 두 개(개인정보제공·주민번호제공)를 **둘 다** 체크해야 신청된다.
/// 저장 시 컨트롤과 컬럼이 엇갈리는데, 그 처리는 리포지토리에 있다.
class CardPage extends ConsumerStatefulWidget {
  const CardPage({super.key});

  @override
  ConsumerState<CardPage> createState() => _CardPageState();
}

class _CardPageState extends ConsumerState<CardPage> {
  bool _agreePersonal = false;
  bool _agreeJumin = false;
  bool _busy = false;

  /// 신청 전 검사(`hasPending`)에 쓰려고 마지막으로 그린 화면 데이터를 들고 있는다.
  CardScreen? _screen;

  Future<void> _apply() async {
    // 원본 alert() 순서 그대로.
    if (!_agreePersonal) {
      _toast('카드학생증 신청시, 개인정보제공 동의를 체크하셔야 합니다.');
      return;
    }
    if (!_agreeJumin) {
      _toast('카드학생증 신청시, 주민번호제공 동의를 체크하셔야 합니다.');
      return;
    }
    if (_screen?.hasPending ?? false) {
      _toast('이미 신청되었습니다.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('카드학생증 신청'),
        content: const Text('카드학생증을 신청하시겠습니까?'),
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
          .applyCard(agreePersonal: _agreePersonal, agreeJumin: _agreeJumin),
      '신청이 완료되었습니다.',
    );
  }

  /// 취소 대상은 **처리 전 "신청" 행**이다. 첫 행(예전 승인분)을 넘기면
  /// 엉뚱한 이력을 지우려 들게 된다.
  Future<void> _cancel(CardScreen d) async {
    final c = d.pending;
    if (c == null) {
      _toast('취소할 수 있는 신청 내역이 없습니다.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('신청 취소'),
        content: const Text('카드학생증 신청을 취소하시겠습니까?'),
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
      () => ref.read(haksaengRepositoryProvider).cancelCard(c),
      '카드학생증 신청취소가 완료되었습니다.',
    );
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      _toast(done);
      ref.invalidate(cardProvider);
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('카드학생증신청')),
      body: AsyncTabBody(
        value: ref.watch(cardProvider),
        onRefresh: () async => ref.invalidate(cardProvider),
        builder: (d) {
          _screen = d;
          final pending = d.pending;
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (d.notice.isNotEmpty)
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Text(d.notice, style: t.textTheme.bodySmall),
                  ),
                ),

              // ── 신청 이력 전부
              //
              // 지난 발급과 새 신청이 함께 쌓인다. 하나만 보여 주면
              // "승인 완료라 취소 불가"처럼 사실과 어긋난 화면이 된다.
              if (d.requests.isEmpty)
                const InfoCard(
                  title: '신청 이력',
                  children: [InfoRow('안내', '신청 이력이 없습니다')],
                )
              else ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 2),
                  child: Text(
                    '신청 이력 (${d.requests.length})',
                    style: t.textTheme.titleSmall,
                  ),
                ),
                for (final c in d.requests)
                  InfoCard(
                    title: c.sinchDt.isEmpty ? '신청' : c.sinchDt,
                    trailing: c.jinhaengNm.isEmpty
                        ? null
                        : SjTag(c.jinhaengNm, muted: !c.approved),
                    children: [
                      InfoRow('대학', c.daehakNm),
                      InfoRow('학과', c.hakgwaNm),
                      InfoRow(
                        '학년',
                        c.haknyeon.isEmpty ? '' : '${c.haknyeon}학년',
                      ),
                      InfoRow('학번', c.hakbeon),
                      InfoRow('성명', c.name),
                      InfoRow('학적상태', c.hakjeokStNm),
                    ],
                  ),
              ],

              // ── 처리 전 신청이 있으면 취소, 없으면 신청 폼
              if (pending != null)
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '신청 접수됨',
                          style: t.textTheme.titleSmall?.copyWith(
                            color: t.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${pending.sinchDt} 신청이 처리를 기다리고 있습니다.\n'
                          '승인 전까지는 취소할 수 있습니다.',
                          style: t.textTheme.bodySmall?.copyWith(
                            color: t.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: _busy ? null : () => _cancel(d),
                            child: const Text('신청 취소'),
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '신청하기',
                          style: t.textTheme.titleSmall?.copyWith(
                            color: t.colorScheme.primary,
                          ),
                        ),
                        if (d.requests.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '이전 발급 이력이 있어도 처리 중인 신청이 없으면 다시 신청할 수 있습니다.',
                              style: t.textTheme.bodySmall?.copyWith(
                                color: t.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        if (!d.enrolled)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '카드학생증신청은 재학생만 가능합니다.',
                              style: t.textTheme.bodySmall?.copyWith(
                                color: t.colorScheme.error,
                              ),
                            ),
                          ),
                        CheckboxListTile(
                          value: _agreePersonal,
                          onChanged: _busy
                              ? null
                              : (v) =>
                                    setState(() => _agreePersonal = v ?? false),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('개인정보제공에 동의합니다'),
                        ),
                        CheckboxListTile(
                          value: _agreeJumin,
                          onChanged: _busy
                              ? null
                              : (v) => setState(() => _agreeJumin = v ?? false),
                          contentPadding: EdgeInsets.zero,
                          controlAffinity: ListTileControlAffinity.leading,
                          title: const Text('주민번호제공에 동의합니다'),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: (_busy || !d.enrolled) ? null : _apply,
                            child: const Text('신청하기'),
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
