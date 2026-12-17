import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/demo/demo_errors.dart';
import '../../core/demo/demo_profile.dart';
import '../semester/semester.dart';
import 'sugang_models.dart';

/// 수강 섹션: 수강상담내역 · 수강가능학점 · 휴보강 · 수강철회.
///
/// 데모판은 학교 서버 대신 예시 행(row)을 돌려준다. 모델은 원래 앱과 같은
/// 행 형식을 읽으므로 화면 코드는 그대로다. 신청·취소는 처리하지 않는다.
class SugangRepository {
  SugangRepository(this._ref);
  // ignore: unused_field
  final Ref _ref;

  /// 조회 기준 학기.
  static (String, String) currentTerm() {
    final now = DateTime.now();
    return ('${now.year}', now.month >= 7 ? '2' : '1');
  }

  /// 수강상담내역조회.
  Future<SangdamRecord?> sangdam(String year, String hakgi) => demoDelay(
    SangdamRecord.from(
      {
        'NAME': DemoProfile.name,
        'NOW_HAKGWA_NM': DemoProfile.dept,
        'HAKNYEON': '3',
        'HAKJEOK_ST_NM': '재학',
        'SUGANG_YN': '○',
      },
      {
        'SANGDAM_DT': demoYmd(-40),
        'SANGDAM_CONTENTS':
            '전공 선택 과목 구성과 졸업 요건을 함께 확인했습니다. '
            '머신러닝 기초 수강 후 다음 학기 딥러닝 과목을 권장했습니다.',
      },
    ),
  );

  /// 수강가능학점조회. 안내문도 함께.
  Future<({SugangLimit? limit, String notice})> sugangLimit(
    String year,
    String hakgi,
  ) => demoDelay((
    limit: SugangLimit({
      'NAME': DemoProfile.name,
      'YEAR': year,
      'HAKGI': hakgi,
      'SUGANG_ENBL_HAKJEOM_TXT': '17 / 21',
      'SUGANG_HAKJEOM': 17,
      'YEAR_ENV_HAKJEOM_TXT': '35 / 42',
      'YEAR_ISU_HAKJEOM': 35,
      'JOLUP_HAKJEOM': 130,
      'IWOL_HAKJEOM': 0,
      'JIKJEON_SUGANG_HAKJEOM': 18,
      'HAKSA_GYEONGGO_YN': '0',
      'TOT_OCU_HAKJEOM': '0',
      'HAKGI_OCU_HAKJEOM': '0',
      'TOT_KMOOC_HAKJEOM': '0',
      'HAKGI_KMOOC_HAKJEOM': '0',
    }),
    notice: '데모 안내문입니다.\n학기당 최대 신청 학점은 직전 학기 성적에 따라 달라집니다.',
  ));

  /// 휴보강조회. 다가오는 수요일 휴강 → 그 주 금요일 보강 (교시별 1행).
  Future<List<HyubogangRecord>> hyubogang(String year, String hakgi) {
    final now = DateTime.now();
    final off = (DateTime.wednesday - now.weekday + 7) % 7;
    final cancel = off == 0 ? 7 : off;
    final jucha = '${demoSemesterFor(now.add(Duration(days: cancel))).jucha}주차';
    return demoDelay([
      for (final gyosi in ['5', '6'])
        HyubogangRecord({
          'YEAR': year,
          'HAKGI': hakgi,
          'GWAMOK_CD': 'DM1003',
          'GWAMOK_NM': '머신러닝 기초',
          'GYOSU_NM': '박지훈',
          'HAKGWA_NM': DemoProfile.dept,
          'BUNBAN': 1,
          'GANGUI_DT': demoYmd(cancel),
          'YOIL_NM': _yoil(cancel),
          'GYOSI': gyosi,
          'GANGUI_JUCHA_NM': jucha,
          'BOGANG_DT': demoYmd(cancel + 2),
          'BOGANG_YOIL_NM': _yoil(cancel + 2),
          'BOGANG_GYOSI': gyosi,
          'BOGANG_JUCHA_NM': jucha,
          'BOGANG_GYOSU_NM': '박지훈',
          'HOSIL_NM_NO': '미래관 (205)',
        }),
    ]);
  }

  /// 수강철회신청 화면 — 수강 과목과 이미 낸 철회 신청.
  Future<({List<CheolhoeCourse> courses, List<CheolhoeRequest> requests})>
  cheolhoe(String year, String hakgi) => demoDelay((
    courses: [
      for (final (cd, nm, isu, prof) in const [
        ('DM1001', '자료구조', '전공필수', '김민준'),
        ('DM1002', '데이터베이스', '전공선택', '이서연'),
        ('DM2001', '글쓰기와 소통', '교양필수', '한도윤'),
      ])
        CheolhoeCourse({
          'GWAMOK_CD': cd,
          'GWAMOK_NM': nm,
          'ISU_NM': isu,
          'GYOSU_NM': prof,
          'HAKGWA_NM': DemoProfile.dept,
          'HAKJEOM': 3,
          'BUNBAN': 1,
          'YEAR': year,
          'HAKGI': hakgi,
          'CHEOLHOE_CNT': 0,
          'EOPMUILJEONG_YN': 'Y',
        }),
    ],
    requests: const <CheolhoeRequest>[],
  ));

  Future<void> applyCheolhoe(CheolhoeCourse course) async =>
      throw const DemoReadOnlyException();

  Future<void> cancelCheolhoe(
    CheolhoeRequest request,
    String year,
    String hakgi,
  ) async => throw const DemoReadOnlyException();
}

String _yoil(int days) {
  final wd = DateTime.now().add(Duration(days: days)).weekday;
  return '${const ['월', '화', '수', '목', '금', '토', '일'][wd - 1]}요일';
}

final sugangRepositoryProvider = Provider<SugangRepository>(
  (ref) => SugangRepository(ref),
);

SugangRepository _repo(Ref ref) => ref.read(sugangRepositoryProvider);

/// 학기는 `YYYY-H` 문자열로 넘긴다.
(String, String) splitTerm(String term) {
  final p = term.split('-');
  return (p[0], p[1]);
}

final sangdamProvider = FutureProvider.family((ref, String term) {
  final (y, h) = splitTerm(term);
  return _repo(ref).sangdam(y, h);
});

final sugangLimitProvider = FutureProvider.family((ref, String term) {
  final (y, h) = splitTerm(term);
  return _repo(ref).sugangLimit(y, h);
});

final hyubogangProvider = FutureProvider.family((ref, String term) {
  final (y, h) = splitTerm(term);
  return _repo(ref).hyubogang(y, h);
});

final cheolhoeProvider = FutureProvider.family((ref, String term) {
  final (y, h) = splitTerm(term);
  return _repo(ref).cheolhoe(y, h);
});
