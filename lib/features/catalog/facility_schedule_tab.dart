import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/now.dart';
import '../../data/catalog/catalog_course.dart';
import '../../data/catalog/catalog_repository.dart';
import '../../data/catalog/facility_schedule.dart';
import '../../data/timetable/course.dart';
import '../timetable/week_grid.dart';

enum FacilityKind { room, professor }

/// 강의실 시간표 / 교수님 시간표 — 개설강좌 전체에서 골라 주간 시간표로 보여준다.
class FacilityScheduleTab extends ConsumerStatefulWidget {
  const FacilityScheduleTab({super.key, required this.kind});
  final FacilityKind kind;

  @override
  ConsumerState<FacilityScheduleTab> createState() =>
      _FacilityScheduleTabState();
}

class _FacilityScheduleTabState extends ConsumerState<FacilityScheduleTab> {
  final _controller = TextEditingController();
  String? _selected;

  bool get _isRoom => widget.kind == FacilityKind.room;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(catalogAllProvider);
    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('불러오지 못했습니다.\n$e', textAlign: TextAlign.center),
        ),
      ),
      data: (res) {
        final all = res.value;
        if (all == null) {
          return const Center(child: CircularProgressIndicator());
        }
        return _body(all);
      },
    );
  }

  Widget _body(List<CatalogCourse> all) {
    final options = _isRoom ? distinctRooms(all) : distinctProfessors(all);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Autocomplete<String>(
            optionsBuilder: (value) {
              if (value.text.trim().isEmpty) return const Iterable.empty();
              final q = value.text.trim();
              return options.where((o) => o.contains(q));
            },
            onSelected: (v) => setState(() => _selected = v),
            fieldViewBuilder: (context, controller, focusNode, onSubmit) {
              return TextField(
                controller: controller,
                focusNode: focusNode,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: _isRoom ? '강의실 검색 (예: 테크노관 202)' : '교수님 이름 검색',
                  prefixIcon: const Icon(Icons.search, size: 20),
                  border: const OutlineInputBorder(),
                  suffixIcon: controller.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.clear, size: 18),
                          onPressed: () {
                            controller.clear();
                            setState(() => _selected = null);
                          },
                        ),
                ),
              );
            },
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _selected == null
              ? Center(
                  child: Text(_isRoom ? '강의실을 검색해 선택하세요.' : '교수님 이름을 검색해 선택하세요.'),
                )
              : _Schedule(kind: widget.kind, target: _selected!, all: all),
        ),
      ],
    );
  }
}

class _Schedule extends ConsumerWidget {
  const _Schedule({required this.kind, required this.target, required this.all});
  final FacilityKind kind;
  final String target;
  final List<CatalogCourse> all;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final blocks = kind == FacilityKind.room
        ? roomBlocks(all, target)
        : professorBlocks(all, target);
    final now = ref.watch(minuteTickProvider).valueOrNull ?? knutNow();
    final current = blockAt(blocks, now);

    return Column(
      children: [
        _StatusBanner(kind: kind, target: target, current: current),
        Expanded(
          child: WeekGrid(
            blocks: blocks,
            onTap: (b) => _showBlockInfo(context, b),
          ),
        ),
      ],
    );
  }

  void _showBlockInfo(BuildContext context, TimetableBlock b) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(b.course.gwamokNm, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            _infoRow(Icons.person_outline, b.course.professor),
            _infoRow(Icons.meeting_room_outlined, b.course.room),
            _infoRow(Icons.schedule, b.course.rawTime),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String value) {
    if (value.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Icon(icon, size: 16),
          const SizedBox(width: 8),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class _StatusBanner extends StatelessWidget {
  const _StatusBanner({
    required this.kind,
    required this.target,
    required this.current,
  });
  final FacilityKind kind;
  final String target;
  final TimetableBlock? current;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final busy = current != null;
    final label = kind == FacilityKind.room ? '강의실' : '교수님';
    final text = busy
        ? (kind == FacilityKind.room
              ? '지금 「${current!.course.gwamokNm}」 수업 중'
              : '지금 「${current!.course.gwamokNm}」 강의 중')
        : '지금 수업 없음';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      color: busy
          ? t.colorScheme.errorContainer
          : t.colorScheme.secondaryContainer,
      child: Row(
        children: [
          Icon(
            busy ? Icons.circle : Icons.check_circle_outline,
            size: 16,
            color: busy
                ? t.colorScheme.onErrorContainer
                : t.colorScheme.onSecondaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '$label $target · $text',
              style: t.textTheme.bodyMedium?.copyWith(
                color: busy
                    ? t.colorScheme.onErrorContainer
                    : t.colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.w600,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
