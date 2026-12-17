import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/cache_providers.dart';
import '../../core/cache/resource.dart';
import '../../core/cache/swr.dart';
import '../../core/demo/demo_catalog.dart';
import '../../core/demo/demo_errors.dart';
import '../semester/semester.dart';
import 'catalog_course.dart';

/// 검색 조건. 값이 빈 문자열이면 전체.
class CatalogQuery {
  const CatalogQuery({
    required this.year,
    required this.hakgi,
    this.keyword = '',
    this.campusGb = '',
    this.gyogwaGb = '',
    this.haknyeon = '',
  });

  final String year;
  final String hakgi;

  /// 과목명·과목코드 키워드.
  final String keyword;
  final String campusGb;
  final String gyogwaGb;
  final String haknyeon;
}

/// 강좌개설현황. 데모판은 [demoCatalog] 의 예시 강좌를 검색한다.
class CatalogRepository {
  CatalogRepository(this._ref);
  final Ref _ref;

  /// 검색 필터용 코드 목록.
  Future<
    ({List<CodeItem> campus, List<CodeItem> gyogwa, List<CodeItem> haknyeon})
  >
  combos() => demoDelay((
    campus: demoCampuses,
    gyogwa: demoGyogwa,
    haknyeon: const [
      CodeItem('1', '1학년'),
      CodeItem('2', '2학년'),
      CodeItem('3', '3학년'),
      CodeItem('4', '4학년'),
    ],
  ));

  Future<List<CatalogCourse>> search(CatalogQuery q) {
    String name(List<CodeItem> items, String code) =>
        items.firstWhere((c) => c.code == code, orElse: () => CodeItem(code, code)).name;
    final kw = q.keyword.trim();
    return demoDelay([
      for (final c in demoCatalog(q.year, q.hakgi))
        if ((kw.isEmpty || c.gwamokNm.contains(kw) || c.gwamokCd.contains(kw)) &&
            (q.campusGb.isEmpty || c.campusNm == name(demoCampuses, q.campusGb)) &&
            (q.gyogwaGb.isEmpty || c.isuNm == name(demoGyogwa, q.gyogwaGb)) &&
            (q.haknyeon.isEmpty || c.haknyeon == q.haknyeon))
          c,
    ]);
  }

  /// 학기 전체 개설강좌 (필터 없음) — 강의실/교수별 시간표 조회용.
  /// 반정적 데이터라 SWR 캐시.
  Stream<Resource<List<CatalogCourse>>> watchAll(
    Semester sem, {
    bool force = false,
  }) {
    final db = _ref.read(appDbProvider);
    return swr<List<CatalogCourse>>(
      db: db,
      key: 'catalog/all/${sem.key}',
      freshness: Freshness.semi,
      forceRefresh: force,
      fetch: () => search(CatalogQuery(year: sem.year, hakgi: sem.hakgi)),
      encode: (list) => list.map((c) => c.toJson()).toList(),
      decode: (json) => (json as List)
          .map((e) => CatalogCourse.fromJson((e as Map).cast<String, dynamic>()))
          .toList(),
    );
  }
}

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogRepository(ref),
);

final catalogCombosProvider = FutureProvider(
  (ref) => ref.read(catalogRepositoryProvider).combos(),
);

/// 현재 학기 전체 개설강좌 — 강의실/교수별 시간표 탭의 데이터 소스.
final catalogAllProvider = StreamProvider<Resource<List<CatalogCourse>>>((
  ref,
) async* {
  final sem = await ref.watch(currentSemesterProvider.future);
  yield* ref.read(catalogRepositoryProvider).watchAll(sem);
});
