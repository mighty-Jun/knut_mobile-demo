import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/cache_providers.dart';
import '../../core/cache/resource.dart';
import '../../core/cache/swr.dart';
import '../../core/demo/demo_errors.dart';
import '../../core/demo/demo_library.dart';
import 'library_models.dart';

/// 도서관 대출조회. 자주 바뀌지 않지만 방금 빌린 책은 바로 보여야 하니
/// [Freshness.dynamic_](15분) 로 둔다. 데모판은 [demoLoans] 를 쓴다.
class LibraryRepository {
  LibraryRepository(this._ref);
  final Ref _ref;

  Stream<Resource<MyLoans>> watchLoans({bool force = false}) {
    final db = _ref.read(appDbProvider);
    return swr<MyLoans>(
      db: db,
      key: 'library/loans/demo',
      freshness: Freshness.dynamic_,
      forceRefresh: force,
      fetch: () => demoDelay(demoLoans()),
      encode: (m) => m.toJson(),
      decode: (j) => MyLoans.fromJson((j as Map).cast<String, dynamic>()),
    );
  }

  Future<void> refreshLoans() => watchLoans(force: true).drain<void>();

  /// 대출 한 건 연장. 데모판은 처리하지 않고 안내만 돌려준다.
  Future<RenewResult> renew(Loan loan) => demoDelay(
    const RenewResult(success: false, message: '데모판에서는 연장이 처리되지 않습니다'),
  );
}

final libraryRepositoryProvider = Provider<LibraryRepository>(
  LibraryRepository.new,
);

/// 내 대출 현황.
final myLoansProvider = StreamProvider<Resource<MyLoans>>((ref) async* {
  yield* ref.watch(libraryRepositoryProvider).watchLoans();
});

/// 검색 한 페이지. 질의마다 달라 캐시하지 않는다.
final bookSearchProvider =
    FutureProvider.family<
      SearchPage,
      ({String query, int page, String filter})
    >((ref, arg) async {
      if (arg.query.trim().isEmpty) {
        return SearchPage(
          query: arg.query,
          page: arg.page,
          totalCount: 0,
          hits: const [],
        );
      }
      return demoDelay(demoSearch(arg.query, arg.page));
    });

/// 좁히기 선택지. 질의에만 달렸고 필터에는 달리지 않는다 — 고르는 순간
/// 다른 선택지가 사라지지 않게 하려는 것이다.
final searchFacetsProvider = FutureProvider.family<SearchFacets, String>((
  ref,
  query,
) async {
  if (query.trim().isEmpty) {
    return const SearchFacets(branches: [], types: []);
  }
  return demoDelay(demoFacets(query));
});

/// 공지 목록 한 페이지. 첫 쪽은 SWR 로 캐시해 오프라인에서도 뜨게 한다.
final noticeListProvider = StreamProvider.family<Resource<NoticePage>, int>((
  ref,
  page,
) async* {
  final db = ref.read(appDbProvider);
  yield* swr<NoticePage>(
    db: db,
    key: 'library/notices/$page',
    freshness: Freshness.dynamic_,
    fetch: () => demoDelay(demoNoticePage(page)),
    encode: (p) => p.toJson(),
    decode: (j) => NoticePage.fromJson((j as Map).cast<String, dynamic>()),
  );
});

/// 공지 본문. 한 번 연 글은 잘 바뀌지 않는다.
final noticeDetailProvider =
    StreamProvider.family<Resource<NoticeDetail>, String>((
      ref,
      articleId,
    ) async* {
      final db = ref.read(appDbProvider);
      yield* swr<NoticeDetail>(
        db: db,
        key: 'library/notice/$articleId',
        freshness: Freshness.semi,
        fetch: () => demoDelay(demoNoticeDetail(articleId)),
        encode: (d) => d.toJson(),
        decode: (j) =>
            NoticeDetail.fromJson((j as Map).cast<String, dynamic>()),
      );
    });

/// 자료 상세.
final bookDetailProvider = FutureProvider.family<BookDetail, String>(
  (ref, cid) => demoDelay(demoBookDetail(cid)),
);
