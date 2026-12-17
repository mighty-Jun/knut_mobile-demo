import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/common/gigan_check.dart';

/// 학기를 고르는 신청·조회 화면들의 공통 껍데기.
class TermScaffold extends StatefulWidget {
  const TermScaffold({
    super.key,
    required this.title,
    required this.builder,
    this.bottom,
  });

  final String title;
  final Widget Function(String term) builder;

  /// 앱바 아래 고정 영역(신청기간 배너 등).
  final PreferredSizeWidget? bottom;

  @override
  State<TermScaffold> createState() => _TermScaffoldState();
}

class _TermScaffoldState extends State<TermScaffold> {
  late String _term;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _term = '${now.year}-${now.month >= 7 ? 2 : 1}';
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
        bottom: widget.bottom,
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

/// 신청기간 안내 줄. 서버(`giganChk`)가 만든 문구를 그대로 보여준다.
class GiganBanner extends ConsumerWidget {
  const GiganBanner({super.key, required this.menuCd});
  final String menuCd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    return ref
        .watch(giganCheckProvider(menuCd))
        .maybeWhen(
          data: (g) {
            if (g == null) return const SizedBox.shrink();
            final c = g.open ? t.colorScheme.primary : t.colorScheme.error;
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    g.open ? Icons.event_available : Icons.event_busy,
                    size: 17,
                    color: c,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      g.open
                          ? '신청 기간입니다\n${g.period}'
                          : (g.message.isEmpty
                                ? '신청 기간이 아닙니다\n${g.period}'
                                : g.message),
                      style: t.textTheme.bodySmall?.copyWith(color: c),
                    ),
                  ),
                ],
              ),
            );
          },
          orElse: () => const SizedBox.shrink(),
        );
  }
}

/// 화면 안에서 신청기간 여부만 필요할 때.
bool giganOpen(WidgetRef ref, String menuCd) => ref
    .watch(giganCheckProvider(menuCd))
    .maybeWhen(data: (g) => g?.open ?? false, orElse: () => false);

/// 신청·조회 화면들이 쓰는 단순 태그.
class SjTag extends StatelessWidget {
  const SjTag(this.text, {super.key, this.danger = false, this.muted = false});
  final String text;
  final bool danger;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = danger
        ? t.colorScheme.error
        : (muted ? t.colorScheme.outline : t.colorScheme.primary);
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

/// 학기 문자열 `YYYY-H` → `YYYY년 H학기`.
String termLabel(String term) {
  final p = term.split('-');
  return p.length < 2 ? term : '${p[0]}년 ${p[1]}학기';
}
