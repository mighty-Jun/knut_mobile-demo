import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/dorm/dorm_models.dart';
import '../../data/dorm/dorm_repository.dart';

/// 생활관 상벌조회.
///
/// 상벌점은 **해당 연도 동안만 유효**하므로 연도별로 끊어서 보여주고
/// 합계도 선택한 연도 것만 계산한다.
class SangbeolPage extends ConsumerStatefulWidget {
  const SangbeolPage({super.key});

  @override
  ConsumerState<SangbeolPage> createState() => _SangbeolPageState();
}

class _SangbeolPageState extends ConsumerState<SangbeolPage> {
  String? _year;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(sangbeolProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('생활관 상벌조회')),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('$e', textAlign: TextAlign.center),
          ),
        ),
        data: (all) {
          if (all.isEmpty) {
            return const Center(child: Text('상벌 내역이 없습니다.'));
          }
          final years = {for (final r in all) r.year}.toList()
            ..sort((a, b) => b.compareTo(a));
          final year = years.contains(_year) ? _year! : years.first;
          final list = all.where((r) => r.year == year).toList();

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(sangbeolProvider),
            child: Column(
              children: [
                _YearBar(
                  years: years,
                  selected: year,
                  onSelected: (y) => setState(() => _year = y),
                ),
                _Summary(list: list, year: year),
                const Divider(height: 1),
                Expanded(
                  child: ListView.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) => _Tile(list[i]),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _YearBar extends StatelessWidget {
  const _YearBar({
    required this.years,
    required this.selected,
    required this.onSelected,
  });

  final List<String> years;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        itemCount: years.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => ChoiceChip(
          label: Text('${years[i]}년'),
          selected: years[i] == selected,
          onSelected: (_) => onSelected(years[i]),
        ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.list, required this.year});
  final List<SangbeolRecord> list;
  final String year;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    var sang = 0, beol = 0;
    for (final r in list) {
      if (r.isSang) {
        sang += r.point;
      } else {
        beol += r.point;
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Stat(label: '상점', value: sang, color: t.colorScheme.primary),
              const SizedBox(width: 12),
              _Stat(label: '벌점', value: beol, color: t.colorScheme.error),
              const SizedBox(width: 12),
              _Stat(
                label: '합계',
                value: sang - beol,
                color: t.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '$year년 기준 · 상벌점은 해당 연도에만 유효합니다',
            style: t.textTheme.bodySmall?.copyWith(
              color: t.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.color});
  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: t.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: t.textTheme.labelMedium?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '$value',
              style: t.textTheme.titleLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile(this.r);
  final SangbeolRecord r;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final color = r.isSang ? t.colorScheme.primary : t.colorScheme.error;
    return ListTile(
      leading: CircleAvatar(
        radius: 18,
        backgroundColor: color.withValues(alpha: 0.12),
        child: Text(
          '${r.isSang ? '+' : '-'}${r.point}',
          style: t.textTheme.labelMedium?.copyWith(
            color: color,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      title: Text(r.reason.isEmpty ? r.name : r.reason),
      subtitle: Text(
        [
          if (r.hakgi.isNotEmpty) '${r.hakgi}학기',
          formatYmd(r.date),
          if (r.hosilNm.isNotEmpty) r.hosilNm,
          if (r.note.isNotEmpty && r.note != r.reason) r.note,
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        r.name,
        style: t.textTheme.labelMedium?.copyWith(color: color),
      ),
    );
  }
}
