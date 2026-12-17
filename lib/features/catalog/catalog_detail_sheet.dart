import 'package:flutter/material.dart';

import '../../core/demo/demo_snack.dart';

import '../../data/catalog/catalog_course.dart';

void showCatalogDetail(BuildContext context, CatalogCourse c) {
  showModalBottomSheet(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _CatalogDetailSheet(c),
  );
}

class _CatalogDetailSheet extends StatelessWidget {
  const _CatalogDetailSheet(this.c);
  final CatalogCourse c;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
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
          Text(c.gwamokNm, style: t.textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            [
              if (c.hakgwaNm.isNotEmpty) c.hakgwaNm,
              if (c.bunban.isNotEmpty) '${c.bunban}분반',
              if (c.isClosed) '폐강',
            ].join(' · '),
            style: t.textTheme.bodyMedium?.copyWith(
              color: c.isClosed
                  ? t.colorScheme.error
                  : t.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 20),
          _row(t, Icons.person_outline, '교수', c.gyosuNm),
          _row(t, Icons.schedule, '시간', c.timeNm),
          _row(t, Icons.meeting_room_outlined, '강의실', c.roomNm),
          _row(t, Icons.school_outlined, '이수구분', c.isuNm),
          _row(
            t,
            Icons.workspace_premium_outlined,
            '학점 · 학년',
            [
              if (c.hakjeom.isNotEmpty) '${c.hakjeom}학점',
              if (c.haknyeon.isNotEmpty) '${c.haknyeon}학년',
            ].join(' · '),
          ),
          _row(t, Icons.place_outlined, '캠퍼스', c.campusNm),
          _row(
            t,
            Icons.groups_outlined,
            '수강인원',
            c.jehanInwon > 0
                ? '${c.sinchInwon} / ${c.jehanInwon}명'
                : '${c.sinchInwon}명',
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => showDemoUnsupported(context, '강의계획서'),
              icon: const Icon(Icons.description_outlined, size: 18),
              label: const Text('강의계획서'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(ThemeData t, IconData icon, String label, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: t.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value, style: t.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}
