import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/cache_providers.dart';
import 'attend_summary.dart';

/// 강좌별 출결 요약 스냅샷 — 전자출결 화면에서 회차를 조회할 때마다 갱신,
/// 시간표/강좌상세가 결석 경고 뱃지에 사용한다. Drift `cache_entries` 에 보관.
class AttendSnapshotRepository {
  AttendSnapshotRepository(this._ref);
  final Ref _ref;

  String get _key => 'attend_snapshot/demo';

  Future<Map<String, CourseAttendance>> read() async {
    try {
      final e = await _ref.read(appDbProvider).getEntry(_key);
      if (e == null) return {};
      final m = jsonDecode(e.payload) as Map<String, dynamic>;
      return {
        for (final entry in m.entries)
          entry.key: CourseAttendance.fromJson(
            (entry.value as Map).cast<String, dynamic>(),
          ),
      };
    } catch (_) {
      return {};
    }
  }

  Future<void> upsert(CourseAttendance a) async {
    if (a.courseKey.isEmpty) return;
    final cur = await read();
    cur[a.courseKey] = a;
    await writeAll(cur);
  }

  Future<void> writeAll(Map<String, CourseAttendance> m) async {
    final payload = jsonEncode(m.map((k, v) => MapEntry(k, v.toJson())));
    await _ref.read(appDbProvider).putEntry(_key, payload, '');
    _ref.invalidate(attendSnapshotProvider);
  }

  Future<void> clear() async {
    await _ref.read(appDbProvider).deleteEntry(_key);
    _ref.invalidate(attendSnapshotProvider);
  }
}

final attendSnapshotRepositoryProvider = Provider<AttendSnapshotRepository>(
  AttendSnapshotRepository.new,
);

/// 강좌키(`CORS_GB|BUNBAN|GWAMOK_CD`) → 출결 요약.
final attendSnapshotProvider = FutureProvider<Map<String, CourseAttendance>>((
  ref,
) {
  return ref.read(attendSnapshotRepositoryProvider).read();
});
