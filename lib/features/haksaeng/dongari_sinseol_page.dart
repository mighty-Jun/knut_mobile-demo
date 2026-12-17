import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/haksaeng/haksaeng_models.dart';
import '../../data/haksaeng/haksaeng_repository.dart';
import '../personal/personal_widgets.dart';
import '../../common/term_widgets.dart';

/// 동아리신설신청 (7010702) — 조회와 취소만.
///
/// 신규 신청은 앱에서 받지 않는다. 원본 안내가 "신청서를 등록하면 자동으로
/// 신청처리됩니다"라고 적어 둔 대로 **신청서 첨부가 필수**인데, 파일 선택에
/// 쓰던 `file_picker` 가 Apache Tika 를 통째로 끌고 와 R8 이 못 줄이는 코드의
/// 42%를 차지했다. 1년에 한 번 쓸까 한 화면 때문에 짊어질 무게가 아니라
/// 판단해 걷어냈다(사용자 결정).
///
/// 신청 전에도 조회 결과가 빈 행 하나로 오므로 행의 존재가 아니라
/// [DongariSinseol.applied] 로 신청 여부를 가른다.
class DongariSinseolPage extends StatelessWidget {
  const DongariSinseolPage({super.key});

  @override
  Widget build(BuildContext context) => TermScaffold(
    title: '동아리신설신청',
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
  bool _busy = false;

  Future<void> _cancel(DongariSinseol r) async {
    final blocked = r.cancelBlockReason;
    if (blocked != null) {
      _toast(blocked);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('신청 취소'),
        content: Text('${r.dongariNm} 신설신청을 취소하시겠습니까?'),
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
      () => ref.read(haksaengRepositoryProvider).cancelDongariSinseol(r),
      '신청이 취소되었습니다.',
    );
  }

  Future<void> _run(Future<void> Function() action, String done) async {
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      _toast(done);
      ref.invalidate(dongariSinseolProvider(widget.term));
    } catch (e) {
      if (mounted) _toast('$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toast(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  String _bunyaNm(DongariSinseolScreen d, String code) {
    for (final b in d.bunyaList) {
      if (b.code == code) return b.name;
    }
    return code;
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return AsyncTabBody(
      value: ref.watch(dongariSinseolProvider(widget.term)),
      onRefresh: () async =>
          ref.invalidate(dongariSinseolProvider(widget.term)),
      builder: (d) {
        final r = d.request;
        final applied = r?.applied ?? false;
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

            if (applied && r != null)
              InfoCard(
                title: r.dongariNm,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (r.approved)
                      const SjTag('승인')
                    else if (r.rejected)
                      const SjTag('반려', danger: true)
                    else
                      const SjTag('신청', muted: true),
                    if (r.cancelBlockReason == null)
                      TextButton(
                        onPressed: _busy ? null : () => _cancel(r),
                        child: const Text('취소'),
                      ),
                  ],
                ),
                children: [
                  InfoRow('활동분야', _bunyaNm(d, r.bunyaGb)),
                  InfoRow('활동목적', r.mokjeok),
                  InfoRow('신청서', r.fileNm),
                  InfoRow('신청일', r.sinchDt),
                  InfoRow('승인일', r.seunginDt),
                  InfoRow('반려사유', r.banryeoSayu),
                  InfoRow('비고', r.bigo),
                ],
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
                        '신설 신청',
                        style: t.textTheme.titleSmall?.copyWith(
                          color: t.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        d.enrolled
                            ? '신설 신청은 신청서 파일을 첨부해야 해서 통합정보시스템 웹에서 해 주세요.\n'
                                  '신청하고 나면 여기서 진행 상황을 보고 취소할 수 있습니다.'
                            : '재학생만이 동아리 신설신청할 수 있습니다.',
                        style: t.textTheme.bodySmall?.copyWith(
                          color: d.enrolled ? null : t.colorScheme.error,
                        ),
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
