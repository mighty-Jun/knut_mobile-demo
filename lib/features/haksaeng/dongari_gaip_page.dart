import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/haksaeng/haksaeng_models.dart';
import '../../data/haksaeng/haksaeng_repository.dart';
import '../personal/personal_widgets.dart';
import '../../common/term_widgets.dart';

/// 동아리가입신청 (7010703).
///
/// 목록 컬럼이 뜻을 배신한다 — `NAME` 은 내가 아니라 **동아리회장**이고,
/// `SINCH_DT` 는 내 신청일이 아니라 **동아리 신설일자**다(원본 그리드 헤더).
class DongariGaipPage extends ConsumerStatefulWidget {
  const DongariGaipPage({super.key});

  @override
  ConsumerState<DongariGaipPage> createState() => _DongariGaipPageState();
}

class _DongariGaipPageState extends ConsumerState<DongariGaipPage> {
  final _query = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _apply(DongariGaipScreen d, Dongari x) async {
    if (!d.enrolled) {
      _toast('재학생만이 동아리 신청할 수 있습니다.');
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('동아리 가입 신청'),
        content: Text('${x.dongariNm}에 가입을 신청하시겠습니까?'),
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

    setState(() => _busy = true);
    try {
      await ref.read(haksaengRepositoryProvider).applyDongariGaip(x);
      if (!mounted) return;
      _toast('가입을 신청했습니다');
      ref.invalidate(dongariGaipProvider);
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
      appBar: AppBar(title: const Text('동아리가입신청')),
      body: AsyncTabBody(
        value: ref.watch(dongariGaipProvider),
        onRefresh: () async => ref.invalidate(dongariGaipProvider),
        builder: (d) {
          final q = _query.text.trim();
          final list = q.isEmpty
              ? d.dongariList
              : d.dongariList
                    .where(
                      (x) =>
                          x.dongariNm.contains(q) || x.hoejangNm.contains(q),
                    )
                    .toList();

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
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                child: TextField(
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: '동아리명 · 회장 이름',
                    border: const OutlineInputBorder(),
                    suffixIcon: q.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () => setState(() => _query.clear()),
                          ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 2),
                child: Text(
                  '동아리 ${list.length}개',
                  style: t.textTheme.labelMedium?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (list.isEmpty)
                const EmptyNote('조건에 맞는 동아리가 없습니다')
              else
                for (final x in list)
                  _DongariCard(
                    dongari: x,
                    enabled: d.enrolled && !x.applied && !_busy,
                    onApply: () => _apply(d, x),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// 동아리 한 곳. 펼치면 가입 현황을 그때 받아 온다.
class _DongariCard extends ConsumerStatefulWidget {
  const _DongariCard({
    required this.dongari,
    required this.enabled,
    required this.onApply,
  });

  final Dongari dongari;
  final bool enabled;
  final VoidCallback onApply;

  @override
  ConsumerState<_DongariCard> createState() => _DongariCardState();
}

class _DongariCardState extends ConsumerState<_DongariCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final x = widget.dongari;
    final t = Theme.of(context);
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
                    x.dongariNm,
                    style: t.textTheme.titleSmall?.copyWith(
                      color: t.colorScheme.primary,
                    ),
                  ),
                ),
                if (x.dongariGb.isNotEmpty) SjTag(x.dongariGb, muted: true),
                const SizedBox(width: 6),
                TextButton(
                  onPressed: widget.enabled ? widget.onApply : null,
                  child: Text(
                    x.applied
                        ? '신청함'
                        : (x.sinchBtn.isEmpty ? '신청' : x.sinchBtn),
                  ),
                ),
              ],
            ),
            // 컬럼명이 아니라 원본 헤더 표기를 따른다.
            InfoRow('동아리회장', x.hoejangNm),
            InfoRow('신설일자', x.sinseolDt),
            InfoRow('회원수', x.huewonCnt == 0 ? '' : '${x.huewonCnt}명'),
            const SizedBox(height: 2),
            InkWell(
              onTap: () => setState(() => _open = !_open),
              child: Row(
                children: [
                  Text(
                    '가입 현황',
                    style: t.textTheme.labelMedium?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  Icon(
                    _open ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
            if (_open) _Hyeonhwang(dongariCd: x.dongariCd),
          ],
        ),
      ),
    );
  }
}

/// 가입 현황 요약.
///
/// 서버는 **다른 학생의 학번**까지 담아 주지만(회원 명단·거절 내역),
/// 앱은 직책별 인원수와 거절 건수로만 보여 준다.
class _Hyeonhwang extends ConsumerWidget {
  const _Hyeonhwang({required this.dongariCd});
  final String dongariCd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    return ref
        .watch(dongariHyeonhwangProvider(dongariCd))
        .when(
          loading: () => const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('$e', style: t.textTheme.bodySmall),
          ),
          data: (h) {
            if (h.memberCount == 0 && h.rejectedCount == 0) {
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('등록된 회원이 없습니다', style: t.textTheme.bodySmall),
              );
            }
            return Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final e in h.byJikchaek.entries)
                        SjTag('${e.key} ${e.value}명'),
                    ],
                  ),
                  if (h.rejectedCount > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      '가입 거절 ${h.rejectedCount}건'
                      '${h.byGeojeolSayu.isEmpty ? '' : ' · ${h.byGeojeolSayu.keys.join(', ')}'}',
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
  }
}
