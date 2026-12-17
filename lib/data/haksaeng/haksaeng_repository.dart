import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/demo/demo_errors.dart';
import '../../core/demo/demo_profile.dart';
import 'haksaeng_models.dart';

/// 학생지원: 상담신청 · 동아리신설신청 · 동아리가입신청 · 카드학생증신청.
///
/// 데모판은 학교 서버 대신 예시 데이터를 돌려준다. 신청·취소는 처리하지 않는다.
class HaksaengRepository {
  HaksaengRepository(this._ref);
  // ignore: unused_field
  final Ref _ref;

  // ───────────────────────── 상담신청 ─────────────────────────

  Future<SangdamScreen> sangdam() => demoDelay(
    SangdamScreen(
      bangbeopList: const [
        HsCode('1', '방문상담'),
        HsCode('2', '전화상담'),
        HsCode('3', '온라인상담'),
      ],
      gyosuList: const [
        HsCode('P001', '김민준'),
        HsCode('P002', '이서연'),
        HsCode('P003', '박지훈'),
      ],
      requests: [
        SangdamRequest({
          'INSA_NO': 'P003',
          'NAME': '박지훈',
          'SANGDAM_BANGBEOP_GB_NM': '방문상담',
          'SANGDAM_DT': demoYmd(5),
          'SANGDAM_TIME': '14:00',
          'SINCH_DT': demoYmd(-1),
          'JINHAENG_ST_NM': '신청',
          'SANGDAM_SINCH_CONTENTS': '대학원 진학과 연구실 선택에 대해 상담하고 싶습니다.',
        }),
      ],
      enrolled: true,
    ),
  );

  /// 고른 날짜를 쓸 수 있는지. 데모판은 주말만 막는다.
  Future<SangdamDateCheck?> sangdamDateCheck(String yyyymmdd) {
    final d = DateTime.parse(yyyymmdd);
    final weekend = d.weekday >= DateTime.saturday;
    return demoDelay(
      SangdamDateCheck({
        'HYUIL_YN': weekend ? '1' : '0',
        'HYUIL_MSG': weekend ? '주말에는 상담을 신청할 수 없습니다.' : '',
        'DAYS': '0',
        'DATE_SEVEN': '',
      }),
    );
  }

  /// 그 교수의 그 날짜에 고를 수 있는 상담 시간.
  Future<List<HsCode>> sangdamTimes({
    required String insaNo,
    required String sangdamDt,
    required String year,
  }) => demoDelay(const [
    HsCode('10', '10:00'),
    HsCode('11', '11:00'),
    HsCode('14', '14:00'),
    HsCode('15', '15:00'),
  ]);

  Future<void> applySangdam({
    required String bangbeopGb,
    required String insaNo,
    required String sangdamDt,
    required String sangdamTime,
    required Set<SangdamYeongyeok> yeongyeok,
    required String contents,
  }) async => throw const DemoReadOnlyException();

  Future<void> cancelSangdam(SangdamRequest r) async =>
      throw const DemoReadOnlyException();

  // ──────────────────── 동아리신설신청 ────────────────────

  Future<DongariSinseolScreen> dongariSinseol(String year, String hakgi) =>
      demoDelay(
        DongariSinseolScreen(
          bunyaList: const [
            HsCode('1', '종교'),
            HsCode('2', '체육'),
            HsCode('3', '문예'),
            HsCode('4', '봉사'),
            HsCode('5', '학술'),
            HsCode('6', '기타'),
          ],
          notice: '데모 안내문입니다.\n동아리 신설은 회원 10명 이상일 때 신청할 수 있습니다.',
          // 신청 전 상태(빈 행)
          request: const DongariSinseol({'HAKJEOK_ST': '1', 'SEUNGIN_GB': '0'}),
        ),
      );

  Future<void> cancelDongariSinseol(DongariSinseol r) async =>
      throw const DemoReadOnlyException();

  // ──────────────────── 동아리가입신청 ────────────────────

  Future<DongariGaipScreen> dongariGaip() => demoDelay(
    DongariGaipScreen(
      notice: '데모 안내문입니다.\n가입 신청 후 동아리 회장의 승인을 받아야 합니다.',
      dongariList: [
        for (final (cd, nm, gb, cnt, applied) in const [
          ('C01', '데이터분석 학회', '학술', 32, true),
          ('C02', '알고리즘 스터디', '학술', 18, false),
          ('C03', '농구 동아리', '체육', 25, false),
          ('C04', '사진 동아리', '문예', 14, false),
        ])
          Dongari({
            'DONGARI_CD': cd,
            'DONGARI_NM': nm,
            'DONGARI_GB': gb,
            'NAME': '데모 회장',
            'SINCH_DT': '20200301',
            'HUEWON_CNT': cnt,
            'SINCH_BTN': applied ? '신청완료' : '신청',
            'SINCH_YN': applied ? '1' : '0',
          }),
      ],
      enrolled: true,
    ),
  );

  /// 한 동아리의 가입 현황(직책별 인원 요약용).
  Future<DongariHyeonhwang> dongariHyeonhwang(String dongariCd) => demoDelay(
    DongariHyeonhwang(
      members: [
        {'JIKCHAEK_GB': '회장'},
        {'JIKCHAEK_GB': '부회장'},
        for (var i = 0; i < 12; i++) {'JIKCHAEK_GB': '회원'},
      ],
      rejected: const [
        {'GEOJEOL_SAYU_GB': '정원 초과'},
      ],
    ),
  );

  Future<void> applyDongariGaip(Dongari d) async =>
      throw const DemoReadOnlyException();

  // ──────────── 카드학생증신청 및 개인정보 동의 ────────────

  Future<CardScreen> card() => demoDelay(
    CardScreen(
      notice: '데모 안내문입니다.\n카드학생증은 신청 후 약 2주 뒤 받을 수 있습니다.',
      requests: [
        CardSincheong({
          'NOW_DAEHAK_NM': '공과대학',
          'NOW_HAKGWA_NM': DemoProfile.dept,
          'HAKNYEON': '3',
          'HAKBEON': DemoProfile.studentId,
          'NAME': DemoProfile.name,
          'SINCH_DT': '20260302',
          'SEUNGIN_GB_NM': '승인',
          'SEUNGIN_GB': '20',
          'HAKJEOK_ST_NM': '재학',
          'HAKJEOK_ST': '1',
        }),
      ],
    ),
  );

  Future<void> applyCard({
    required bool agreePersonal,
    required bool agreeJumin,
  }) async => throw const DemoReadOnlyException();

  Future<void> cancelCard(CardSincheong c) async =>
      throw const DemoReadOnlyException();
}

/// 상담신청 화면 데이터.
class SangdamScreen {
  const SangdamScreen({
    required this.bangbeopList,
    required this.gyosuList,
    required this.requests,
    required this.enrolled,
  });

  /// 방문상담 · 전화상담 · 온라인상담.
  final List<HsCode> bangbeopList;
  final List<HsCode> gyosuList;
  final List<SangdamRequest> requests;

  /// 재학생만 상담을 신청할 수 있다.
  final bool enrolled;

  /// 온라인상담이면 희망일자·희망시간을 받지 않는다.
  ///
  /// 원본은 콤보 인덱스 3(= 목록의 세 번째)으로 판정한다. 인덱스는
  /// 목록 순서가 바뀌면 깨지므로, 앱은 **이름에 "온라인"이 들어가는지**로 본다.
  bool isOnline(String code) {
    for (final b in bangbeopList) {
      if (b.code == code) return b.name.contains('온라인');
    }
    return false;
  }
}

/// 동아리신설신청 화면 데이터.
class DongariSinseolScreen {
  const DongariSinseolScreen({
    required this.bunyaList,
    required this.notice,
    required this.request,
  });

  /// 활동분야 — 종교 · 체육 · 문예 · 봉사 · 학술 · 기타.
  final List<HsCode> bunyaList;
  final String notice;

  /// 신청 전에도 빈 행이 하나 온다. [DongariSinseol.applied] 로 가른다.
  final DongariSinseol? request;

  bool get enrolled => request?.enrolled ?? false;
}

/// 동아리가입신청 화면 데이터.
class DongariGaipScreen {
  const DongariGaipScreen({
    required this.notice,
    required this.dongariList,
    required this.enrolled,
  });

  final String notice;
  final List<Dongari> dongariList;
  final bool enrolled;
}

/// 카드학생증신청 화면 데이터.
class CardScreen {
  const CardScreen({required this.notice, required this.requests});
  final String notice;

  /// 신청 이력 전부. 최신 것이 뒤에 온다.
  final List<CardSincheong> requests;

  /// 아직 처리되지 않은 신청. 취소는 **이 행**을 대상으로 해야 한다 —
  /// 첫 행(예전 승인분)을 넘기면 엉뚱한 것을 지우려 든다.
  CardSincheong? get pending {
    for (final r in requests) {
      if (r.pending) return r;
    }
    return null;
  }

  /// 원본이 신청 버튼에서 거는 검사를 그대로 옮긴 것.
  /// 그리드 전체를 훑어 "신청" 상태 행이 하나라도 있으면 막는다.
  /// **승인 행이 있어도 신청 행이 없으면 재신청이 된다** — 실제로 확인했다.
  bool get hasPending => pending != null;

  /// 학적상태는 어느 행에나 같은 값이 실려 온다.
  bool get enrolled => requests.isEmpty || requests.first.enrolled;
}

final haksaengRepositoryProvider = Provider<HaksaengRepository>(
  (ref) => HaksaengRepository(ref),
);

HaksaengRepository _repo(Ref ref) => ref.read(haksaengRepositoryProvider);

final sangdamProvider = FutureProvider((ref) => _repo(ref).sangdam());

final dongariGaipProvider = FutureProvider((ref) => _repo(ref).dongariGaip());

final cardProvider = FutureProvider((ref) => _repo(ref).card());

final dongariSinseolProvider = FutureProvider.family((ref, String term) {
  final p = term.split('-');
  return _repo(ref).dongariSinseol(p[0], p[1]);
});

/// 동아리 하나의 가입 현황. 카드를 펼칠 때만 부른다.
final dongariHyeonhwangProvider = FutureProvider.family(
  (ref, String dongariCd) => _repo(ref).dongariHyeonhwang(dongariCd),
);
