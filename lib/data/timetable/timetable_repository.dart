import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/demo/demo_courses.dart';
import '../../core/cache/cache_providers.dart';
import '../../core/cache/resource.dart';
import '../../core/cache/swr.dart';
import '../semester/semester.dart';
import 'course.dart';

/// 수강내역(= 시간표 원천). 학기 단위 반정적 데이터 → SWR 캐시.
/// 데모판은 [demoCourses] 의 예시 과목을 쓴다.
class TimetableRepository {
  TimetableRepository(this._ref);
  final Ref _ref;

  Stream<Resource<List<Course>>> watch(Semester sem, {bool force = false}) {
    final db = _ref.read(appDbProvider);

    return swr<List<Course>>(
      db: db,
      key: 'enrollment/${sem.key}',
      freshness: Freshness.semi,
      forceRefresh: force,
      // 데모판: 학교 서버 대신 예시 과목을 돌려준다. 캐시(SWR) 흐름은 원래 앱과 같다.
      fetch: () async => demoCourses(sem),
      encode: (list) => list.map((c) => c.toJson()).toList(),
      decode: (json) => (json as List)
          .map((e) => Course.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
    );
  }

  /// 당겨서 새로고침 — soft TTL 무시하고 강제 조회 후 캐시 갱신.
  Future<void> refresh(Semester sem) => watch(sem, force: true).drain<void>();
}

final timetableRepositoryProvider = Provider<TimetableRepository>(
  TimetableRepository.new,
);

/// 현재 학기 수강내역(코스 목록) 스트림.
final coursesProvider = StreamProvider<Resource<List<Course>>>((ref) async* {
  final sem = await ref.watch(currentSemesterProvider.future);
  yield* ref.watch(timetableRepositoryProvider).watch(sem);
});

/// 시간표 블록 (코스 → 요일별 병합 블록).
final timetableBlocksProvider = Provider<Resource<List<TimetableBlock>>>((ref) {
  final async = ref.watch(coursesProvider);
  return async.when(
    loading: () => const ResourceLoading(),
    error: (e, _) => ResourceError(e),
    data: (res) => res.map(
      loading: (v) => ResourceLoading(v == null ? null : buildBlocks(v)),
      data: (v, at, stale, changed) =>
          ResourceData(buildBlocks(v), at, isStale: stale, changed: changed),
      error: (e, v, at) =>
          ResourceError(e, v == null ? null : buildBlocks(v), at),
    ),
  );
});

/// 지정 학기의 수강내역. 시간표 화면에서 **다른 학기 보기** 할 때 쓴다
/// (현재 학기는 위 [coursesProvider] 가 이미 담당하므로 이걸 다시 부르지 않는다).
/// `autoDispose` — 둘러본 학기마다 provider 가 쌓이면 안 되므로 화면을 벗어나면 버린다.
final coursesForSemesterProvider =
    StreamProvider.autoDispose.family<Resource<List<Course>>, Semester>(
      (ref, sem) => ref.watch(timetableRepositoryProvider).watch(sem),
    );

/// 지정 학기의 시간표 블록.
final timetableBlocksForSemesterProvider = Provider.autoDispose
    .family<Resource<List<TimetableBlock>>, Semester>((ref, sem) {
      final async = ref.watch(coursesForSemesterProvider(sem));
      return async.when(
        loading: () => const ResourceLoading(),
        error: (e, _) => ResourceError(e),
        data: (res) => res.map(
          loading: (v) => ResourceLoading(v == null ? null : buildBlocks(v)),
          data: (v, at, stale, changed) =>
              ResourceData(buildBlocks(v), at, isStale: stale, changed: changed),
          error: (e, v, at) =>
              ResourceError(e, v == null ? null : buildBlocks(v), at),
        ),
      );
    });
