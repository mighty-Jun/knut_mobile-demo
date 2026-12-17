import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart';

/// 금액에 천단위 구분. `1915000` → `1,915,000원`.
String won(int v) {
  final s = v.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '${v < 0 ? '-' : ''}$b원';
}

/// 라벨-값 한 줄. 값이 비면 아예 그리지 않는다 —
/// 개인정보관리는 컬럼이 많고 학생마다 절반쯤은 빈 값이라, 빈 줄을 그대로 두면
/// 화면이 "없음"으로만 가득 찬다.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key, this.emphasize = false});

  final String label;
  final String value;

  /// 금액 합계처럼 눈에 띄어야 하는 줄.
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(
              label,
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: emphasize
                  ? t.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: t.colorScheme.primary,
                    )
                  : t.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

/// 제목 붙은 카드. 안에 [InfoRow] 가 전부 비면 카드째 숨긴다.
class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;

  /// 값이 하나도 없는 묶음은 소제목째 지운다. [InfoRow] 는 자기가 비면 알아서
  /// 안 그리지만, 소제목은 그 사실을 모르므로 여기서 앞뒤를 훑어 판단한다.
  /// 남은 첫 소제목은 구분선을 떼어 카드 맨 위에 선이 뜨지 않게 한다.
  List<Widget> _prune() {
    final out = <Widget>[];
    var first = true;
    for (var i = 0; i < children.length; i++) {
      final c = children[i];
      if (c is! SubHeading) {
        out.add(c);
        continue;
      }
      var hasValue = false;
      for (var j = i + 1; j < children.length; j++) {
        final n = children[j];
        if (n is SubHeading) break;
        if (n is InfoRow) {
          if (n.value.trim().isNotEmpty) {
            hasValue = true;
            break;
          }
        } else {
          hasValue = true; // 우리가 모르는 위젯이면 그리는 쪽으로
          break;
        }
      }
      if (!hasValue) continue;
      out.add(first ? SubHeading(c.text, first: true) : c);
      first = false;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final visible = children.whereType<InfoRow>().where(
      (r) => r.value.trim().isNotEmpty,
    );
    final hasOther = children.any((c) => c is! InfoRow && c is! SubHeading);
    if (visible.isEmpty && !hasOther) return const SizedBox.shrink();

    final pruned = _prune();
    final t = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 6, 12, 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: t.textTheme.titleSmall?.copyWith(
                      color: t.colorScheme.primary,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            const SizedBox(height: 6),
            ...pruned,
          ],
        ),
      ),
    );
  }
}

/// 한 카드 안에서 묶음을 나누는 소제목.
///
/// 수정 버튼 하나가 여러 묶음을 함께 덮을 때 쓴다 — 묶음마다 카드를 따로 두면
/// 버튼이 붙은 카드만 수정되는 것처럼 보인다.
class SubHeading extends StatelessWidget {
  const SubHeading(this.text, {super.key, this.first = false});

  final String text;

  /// 카드의 첫 묶음이면 위쪽 구분선을 넣지 않는다.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!first) const Divider(height: 24),
        Padding(
          padding: const EdgeInsets.only(bottom: 2),
          child: Text(
            text,
            style: t.textTheme.labelMedium?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

/// 조회 결과가 없을 때. 개인정보관리는 해당 없는 탭이 흔하다
/// (다전공 미신청, 조기졸업 미신청 등) — 오류가 아님을 분명히 한다.
class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 40,
              color: t.colorScheme.outlineVariant,
            ),
            const SizedBox(height: 10),
            Text(
              text,
              textAlign: TextAlign.center,
              style: t.textTheme.bodyMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 탭 본문 공통 비동기 껍데기 — 로딩/오류/새로고침을 한 곳에서 처리한다.
class AsyncTabBody<T> extends StatelessWidget {
  const AsyncTabBody({
    super.key,
    required this.value,
    required this.onRefresh,
    required this.builder,
  });

  final AsyncValue<T> value;
  final Future<void> Function() onRefresh;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    return value.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: [
            Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                children: [
                  const Icon(Icons.error_outline, size: 40),
                  const SizedBox(height: 10),
                  Text('$e', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton.tonal(
                    onPressed: onRefresh,
                    child: const Text('다시 시도'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      data: (d) => RefreshIndicator(onRefresh: onRefresh, child: builder(d)),
    );
  }
}
