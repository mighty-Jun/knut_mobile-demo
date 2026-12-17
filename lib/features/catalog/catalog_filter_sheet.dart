import 'package:flutter/material.dart';

import '../../data/catalog/catalog_course.dart';

/// 강좌개설현황 검색 조건.
class CatalogFilters {
  const CatalogFilters({
    this.year = '',
    this.hakgi = '',
    this.campus = '',
    this.gyogwa = '',
    this.haknyeon = '',
  });

  final String year;
  final String hakgi;
  final String campus;
  final String gyogwa;
  final String haknyeon;

  /// 년도·학기는 항상 있어야 하므로 "적용된 필터" 수에서 뺀다.
  int get activeCount =>
      [campus, gyogwa, haknyeon].where((v) => v.isNotEmpty).length;

  CatalogFilters copyWith({
    String? year,
    String? hakgi,
    String? campus,
    String? gyogwa,
    String? haknyeon,
  }) => CatalogFilters(
    year: year ?? this.year,
    hakgi: hakgi ?? this.hakgi,
    campus: campus ?? this.campus,
    gyogwa: gyogwa ?? this.gyogwa,
    haknyeon: haknyeon ?? this.haknyeon,
  );

  static String _name(List<CodeItem> items, String code) =>
      items.where((c) => c.code == code).map((c) => c.name).firstOrNull ?? code;

  /// 현재 조건을 사람이 읽는 짧은 목록으로.
  List<String> chips({
    required List<CodeItem> campusItems,
    required List<CodeItem> gyogwaItems,
    required List<CodeItem> haknyeonItems,
  }) => [
    if (year.isNotEmpty) '$year년 $hakgi학기',
    if (campus.isNotEmpty) _name(campusItems, campus),
    if (gyogwa.isNotEmpty) _name(gyogwaItems, gyogwa),
    if (haknyeon.isNotEmpty) _name(haknyeonItems, haknyeon),
  ];
}

/// 적용을 누르면 새 조건, 취소하면 null.
Future<CatalogFilters?> showCatalogFilters(
  BuildContext context, {
  required CatalogFilters current,
  required List<CodeItem> campus,
  required List<CodeItem> gyogwa,
  required List<CodeItem> haknyeon,
}) => showModalBottomSheet<CatalogFilters>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  builder: (_) => _FilterSheet(
    current: current,
    campus: campus,
    gyogwa: gyogwa,
    haknyeon: haknyeon,
  ),
);

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({
    required this.current,
    required this.campus,
    required this.gyogwa,
    required this.haknyeon,
  });

  final CatalogFilters current;
  final List<CodeItem> campus, gyogwa, haknyeon;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late CatalogFilters _f = widget.current;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final now = DateTime.now().year;
    final years = [for (var y = now + 1; y >= now - 2; y--) '$y'];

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
          Row(
            children: [
              Text('검색 조건', style: t.textTheme.titleMedium),
              const Spacer(),
              TextButton(
                onPressed: () => setState(
                  () => _f = CatalogFilters(year: _f.year, hakgi: _f.hakgi),
                ),
                child: const Text('초기화'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _Group(
            label: '학기',
            child: Row(
              children: [
                Expanded(
                  child: _Choices(
                    value: _f.year,
                    items: [for (final y in years) (y, '$y년')],
                    onChanged: (v) => setState(() => _f = _f.copyWith(year: v)),
                    allowClear: false,
                  ),
                ),
              ],
            ),
          ),
          _Group(
            label: '',
            child: _Choices(
              value: _f.hakgi,
              items: const [('1', '1학기'), ('2', '2학기')],
              onChanged: (v) => setState(() => _f = _f.copyWith(hakgi: v)),
              allowClear: false,
            ),
          ),
          _Group(
            label: '캠퍼스',
            child: _Choices(
              value: _f.campus,
              items: [for (final c in widget.campus) (c.code, c.name)],
              onChanged: (v) => setState(() => _f = _f.copyWith(campus: v)),
            ),
          ),
          _Group(
            label: '교과구분',
            child: _Choices(
              value: _f.gyogwa,
              items: [for (final c in widget.gyogwa) (c.code, c.name)],
              onChanged: (v) => setState(() => _f = _f.copyWith(gyogwa: v)),
            ),
          ),
          _Group(
            label: '학년',
            child: _Choices(
              value: _f.haknyeon,
              items: [for (final c in widget.haknyeon) (c.code, c.name)],
              onChanged: (v) => setState(() => _f = _f.copyWith(haknyeon: v)),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _f),
              child: const Text('적용'),
            ),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label.isNotEmpty) ...[
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
          ],
          child,
        ],
      ),
    );
  }
}

/// 선택지를 전부 펼쳐 보여주는 칩 그룹. 다시 누르면 해제(=전체).
class _Choices extends StatelessWidget {
  const _Choices({
    required this.value,
    required this.items,
    required this.onChanged,
    this.allowClear = true,
  });

  final String value;
  final List<(String, String)> items;
  final ValueChanged<String> onChanged;
  final bool allowClear;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (allowClear)
          ChoiceChip(
            label: const Text('전체'),
            selected: value.isEmpty,
            onSelected: (_) => onChanged(''),
          ),
        for (final (code, name) in items)
          ChoiceChip(
            label: Text(name),
            selected: value == code,
            onSelected: (sel) =>
                onChanged(sel ? code : (allowClear ? '' : code)),
          ),
      ],
    );
  }
}
