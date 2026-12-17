import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/lock/app_lock.dart';
import '../features/lock/app_lock_settings_page.dart';
import '../features/academic/academic_page.dart';
import '../features/attend/attend_page.dart';
import '../features/catalog/catalog_page.dart';
import '../features/dorm/gojang_page.dart';
import '../features/haksaeng/card_page.dart';
import '../features/haksaeng/dongari_gaip_page.dart';
import '../features/haksaeng/dongari_sinseol_page.dart';
import '../features/haksaeng/sangdam_page.dart';
import '../features/janghak/geunro_ilji_page.dart';
import '../features/sugang/sugang_pages.dart';
import '../features/dorm/oebak_page.dart';
import '../features/dorm/sangbeol_page.dart';
import '../features/home/home_page.dart';
import '../features/library/library_page.dart';
import '../features/library/book_detail_page.dart';
import '../features/library/book_search_page.dart';
import '../features/library/loans_page.dart';
import '../features/library/notice_detail_page.dart';
import '../features/library/notices_page.dart';
import '../features/library/seat_map_page.dart';
import '../features/library/seat_rooms_page.dart';
import '../features/more/more_page.dart';
import '../features/notify/notify_settings_page.dart';
import '../features/schedule/academic_schedule_page.dart';
import '../features/shell/app_shell.dart';
import '../features/student_id/student_id_page.dart';
import '../features/timetable/timetable_page.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      // 1단계 잠금: 통정시 메뉴 화면은 탭으로 돌려보내 거기서 인증하게 한다.
      // 1분 넘게 앱 밖에 있다 오면 보고 있던 메뉴 화면도 여기로 걸린다.
      if (ref.read(appLockProvider).tisLocked &&
          LockPolicy.isTisMenuLocation(state.matchedLocation)) {
        return '/academic';
      }
      return null;
    },
    routes: [
      GoRoute(path: '/student-id', builder: (_, _) => const StudentIdPage()),
      GoRoute(path: '/more', builder: (_, _) => const MorePage()),
      GoRoute(
        path: '/settings/notify',
        builder: (_, _) => const NotifySettingsPage(),
      ),
      GoRoute(
        path: '/settings/lock',
        builder: (_, _) => const AppLockSettingsPage(),
      ),
      GoRoute(
        path: '/attend',
        builder: (_, s) =>
            AttendPage(gwamokCd: s.uri.queryParameters['gwamok']),
      ),
      GoRoute(path: '/catalog', builder: (_, _) => const CatalogPage()),
      GoRoute(path: '/library/seats', builder: (_, _) => const SeatRoomsPage()),
      GoRoute(path: '/library/loans', builder: (_, _) => const LoansPage()),
      GoRoute(path: '/library/notices', builder: (_, _) => const NoticesPage()),
      GoRoute(
        path: '/library/notice/:id',
        builder: (_, s) =>
            NoticeDetailPage(articleId: s.pathParameters['id'] ?? ''),
      ),
      GoRoute(
        path: '/library/search',
        builder: (_, s) =>
            BookSearchPage(query: s.uri.queryParameters['q'] ?? ''),
      ),
      GoRoute(
        path: '/library/book/:cid',
        builder: (_, s) => BookDetailPage(cid: s.pathParameters['cid'] ?? ''),
      ),
      GoRoute(
        path: '/library/seats/:roomNo',
        builder: (_, s) => SeatMapPage(
          roomNo: int.tryParse(s.pathParameters['roomNo'] ?? '') ?? 0,
        ),
      ),
      GoRoute(path: '/sugang/sangdam', builder: (_, _) => const SangdamPage()),
      GoRoute(
        path: '/sugang/limit',
        builder: (_, _) => const SugangLimitPage(),
      ),
      GoRoute(
        path: '/sugang/hyubogang',
        builder: (_, _) => const HyubogangPage(),
      ),
      GoRoute(
        path: '/sugang/cheolhoe',
        builder: (_, _) => const CheolhoePage(),
      ),
      GoRoute(path: '/janghak/ilji', builder: (_, _) => const GeunroIljiPage()),
      GoRoute(
        path: '/haksaeng/sangdam',
        builder: (_, _) => const GyosuSangdamPage(),
      ),
      GoRoute(
        path: '/haksaeng/dongari-sinseol',
        builder: (_, _) => const DongariSinseolPage(),
      ),
      GoRoute(
        path: '/haksaeng/dongari-gaip',
        builder: (_, _) => const DongariGaipPage(),
      ),
      GoRoute(path: '/haksaeng/card', builder: (_, _) => const CardPage()),
      GoRoute(path: '/dorm/sangbeol', builder: (_, _) => const SangbeolPage()),
      GoRoute(path: '/dorm/gojang', builder: (_, _) => const GojangPage()),
      GoRoute(path: '/dorm/oebak', builder: (_, _) => const OebakPage()),
      StatefulShellRoute.indexedStack(
        builder: (_, _, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (_, _) => const HomePage()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/timetable',
                builder: (_, _) => const TimetablePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/schedule',
                builder: (_, _) => const AcademicSchedulePage(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/library', builder: (_, _) => const LibraryPage()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/academic',
                builder: (_, _) => const AcademicPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Ref ref) {
    _lockSub = ref.listen(appLockProvider, (prev, next) {
      if (prev?.tisLocked != next.tisLocked) notifyListeners();
    });
  }
  late final ProviderSubscription<AppLockState> _lockSub;

  @override
  void dispose() {
    _lockSub.close();
    super.dispose();
  }
}
