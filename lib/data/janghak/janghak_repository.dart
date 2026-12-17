import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/demo/demo_errors.dart';
import 'janghak_models.dart';

/// 장학 섹션: 교내근로일지작성.
///
/// 데모판은 학교 서버 대신 예시 근로 배정과 일지를 돌려준다. 저장·삭제는
/// 처리하지 않는다. 장학신청처럼 계좌 정보를 다루는 화면은 원래 앱에서도 뺐다.
class JanghakRepository {
  JanghakRepository(this._ref);
  // ignore: unused_field
  final Ref _ref;

  /// 근로 연월 선택지. 학기 안의 달들(`202609` 형태).
  Future<List<GeunroWol>> iljiMonths(String year, String hakgi) {
    final months = hakgi == '1' ? [3, 4, 5, 6] : [9, 10, 11, 12];
    return demoDelay([
      for (final m in months)
        GeunroWol('$year${m.toString().padLeft(2, '0')}', '$m월'),
    ]);
  }

  /// 근로일지 화면 — 배정 정보, 그 달의 일지, 안내문.
  Future<IljiScreen> ilji(String year, String hakgi, String geunroWol) {
    final days = [3, 5, 10, 12, 17];
    return demoDelay(
      IljiScreen(
        baejeong: IljiBaejeong({
          'GEUNRO_BUSEO_CD': 'D01',
          'GEUNRO_BUSEO_NM': '중앙도서관 자료실',
          'JANGHAK_CD': 'J01',
          'JANGHAK_NM': '교내근로장학',
          'GYONAEOE_GB': '1',
          'HAKNYEON': '3',
        }),
        entries: [
          for (final (i, d) in days.indexed)
            IljiEntry({
              'GEUNRO_WOL': geunroWol,
              'GEUNRO_DT': '$geunroWol${d.toString().padLeft(2, '0')}',
              'GEUNRO_STT_TIME': '1300',
              'GEUNRO_END_TIME': '1500',
              'GEUNRO_TIME': 2,
              'GEUNRO_NAEYONG': i.isEven ? '반납 도서 정리 및 서가 배열' : '열람실 좌석 안내',
              'HWAKIN_GB': i < 3 ? '1' : '0',
              'UPDATE_YN': i < 3 ? 'N' : 'Y',
            }),
        ],
        notice: '데모 안내문입니다.\n수업 시간과 겹치는 시간에는 근로할 수 없습니다.',
      ),
    );
  }

  Future<void> saveIlji({
    required String year,
    required String hakgi,
    required String geunroWol,
    required IljiBaejeong baejeong,
    required String geunroDt,
    required String sttTime,
    required String endTime,
    required String naeyong,
    Map<String, dynamic>? existing,
  }) async => throw const DemoReadOnlyException();

  Future<void> deleteIlji(
    IljiEntry e, {
    required String year,
    required String hakgi,
    required String geunroWol,
  }) async => throw const DemoReadOnlyException();

  /// 입력하려는 시각이 수업시간·공휴일과 겹치는지. 데모판은 항상 통과.
  Future<String?> checkIljiConflict({
    required String year,
    required String hakgi,
    required IljiBaejeong baejeong,
    required String geunroDt,
    required String sttTime,
    required String endTime,
    String rid = '',
  }) => demoDelay(null);
}

/// 교내근로일지작성 화면 데이터.
class IljiScreen {
  const IljiScreen({
    required this.baejeong,
    required this.entries,
    required this.notice,
  });

  final IljiBaejeong? baejeong;
  final List<IljiEntry> entries;
  final String notice;

  /// 근로장학생으로 배정돼 있어야 일지를 쓸 수 있다. 원본도 배정이 없으면
  /// "교내 근로일지 입력 대상이 아닙니다" 로 입력을 막는다.
  bool get canWrite => baejeong != null;

  double get totalHours =>
      entries.fold<double>(0, (sum, e) => sum + e.hours);
}

final janghakRepositoryProvider = Provider<JanghakRepository>(
  (ref) => JanghakRepository(ref),
);

JanghakRepository _repo(Ref ref) => ref.read(janghakRepositoryProvider);

/// 학기는 `YYYY-H` 문자열로 넘긴다(성적 섹션과 같은 규칙).
(String, String) _split(String term) {
  final p = term.split('-');
  return (p[0], p[1]);
}

final iljiMonthsProvider = FutureProvider.family((ref, String term) {
  final (y, h) = _split(term);
  return _repo(ref).iljiMonths(y, h);
});

/// `term|geunroWol` 로 묶어 넘긴다 — family 키는 하나뿐이다.
final iljiProvider = FutureProvider.family((ref, String key) {
  final p = key.split('|');
  final (y, h) = _split(p[0]);
  return _repo(ref).ilji(y, h, p.length > 1 ? p[1] : '');
});
