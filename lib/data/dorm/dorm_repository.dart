import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/demo/demo_errors.dart';
import '../catalog/catalog_course.dart' show CodeItem;
import 'dorm_models.dart';

/// 생활관: 상벌조회 · 고장신고 · 외박신청.
///
/// 데모판은 학교 서버 대신 예시 데이터를 돌려준다. 신청·취소는 처리하지 않는다.
class DormRepository {
  DormRepository(this._ref);
  // ignore: unused_field
  final Ref _ref;

  static final _dorm = DormAssignment(
    campusGb: '1',
    dormGb: 'A',
    hosilCd: 'A0412',
    dormNm: '데모생활관 A동',
    hosilNm: '412호',
    campusNm: '데모캠퍼스',
    isResident: true,
    inPeriod: true,
    ipjuSttDt: demoYmd(-100),
    ipjuEndDt: demoYmd(30),
    notice: '데모 안내문입니다.\n고장 신고는 확인 후 순서대로 처리됩니다.',
  );

  // ── 상벌조회 ──────────────────────────────────────────────────────────

  Future<List<SangbeolRecord>> sangbeol() => demoDelay([
    SangbeolRecord(
      year: '2026',
      hakgi: '2',
      isSang: true,
      name: '봉사활동',
      point: 2,
      date: demoYmd(-20),
      reason: '생활관 환경 정리 봉사',
      note: '',
      dormNm: _dorm.dormNm,
      hosilNm: _dorm.hosilNm,
    ),
    SangbeolRecord(
      year: '2026',
      hakgi: '2',
      isSang: false,
      name: '점호 불참',
      point: 1,
      date: demoYmd(-45),
      reason: '정기 점호 불참',
      note: '',
      dormNm: _dorm.dormNm,
      hosilNm: _dorm.hosilNm,
    ),
  ]);

  // ── 고장신고 ──────────────────────────────────────────────────────────

  /// 내 호실 정보 + 안내문 + 기존 신고 내역.
  Future<({DormAssignment? dorm, String notice, List<GojangRecord> records})>
  gojang() => demoDelay((
    dorm: _dorm,
    notice: _dorm.notice,
    records: [
      GojangRecord(
        date: demoYmd(-6),
        dormNm: _dorm.dormNm,
        hosilNm: _dorm.hosilNm,
        content: '책상 스탠드 전구가 깜빡입니다.',
        status: '처리완료',
      ),
      GojangRecord(
        date: demoYmd(-1),
        dormNm: _dorm.dormNm,
        hosilNm: _dorm.hosilNm,
        content: '창문 잠금장치가 헐겁습니다.',
        status: '접수',
      ),
    ],
  ));

  Future<void> submitGojang({
    required DormAssignment dorm,
    required String content,
  }) async => throw const DemoReadOnlyException();

  // ── 외박신청 ──────────────────────────────────────────────────────────

  Future<
    ({DormAssignment? dorm, List<CodeItem> types, List<OebakRecord> records})
  >
  oebak() => demoDelay((
    dorm: _dorm,
    types: const [CodeItem('1', '귀가'), CodeItem('2', '여행'), CodeItem('3', '기타')],
    records: [
      _oebak(-12, -10, '귀가', '본가', '주말 귀가', '2', '승인'),
      _oebak(3, 5, '여행', '부산', '가족 여행', '1', '신청'),
    ]..sort((a, b) => b.sttDt.compareTo(a.sttDt)),
  ));

  static OebakRecord _oebak(
    int stt,
    int end,
    String gb,
    String dest,
    String reason,
    String approvalGb,
    String approvalNm,
  ) => OebakRecord(
    raw: const {},
    sinchDt: demoYmd(stt - 3),
    sttDt: demoYmd(stt),
    endDt: demoYmd(end),
    gigan: '',
    dayCount: '${end - stt}',
    oebakGb: gb == '귀가' ? '1' : '2',
    oebakNm: gb,
    destination: dest,
    reason: reason,
    approvalGb: approvalGb,
    approvalNm: approvalNm,
    approvalDt: approvalGb == '2' ? demoYmd(stt - 2) : '',
  );

  /// 해당 시작일에 겹치는 신청이 있는지. 데모판은 항상 0(겹침 없음).
  Future<int> oebakConflict(String sttDt) => demoDelay(0);

  Future<void> submitOebak({
    required String oebakGb,
    required String sttDt,
    required String endDt,
    required String destination,
    required String reason,
  }) async => throw const DemoReadOnlyException();

  Future<void> cancelOebak(OebakRecord r) async =>
      throw const DemoReadOnlyException();
}

final dormRepositoryProvider = Provider<DormRepository>(
  (ref) => DormRepository(ref),
);

final sangbeolProvider = FutureProvider(
  (ref) => ref.read(dormRepositoryProvider).sangbeol(),
);

final gojangProvider = FutureProvider(
  (ref) => ref.read(dormRepositoryProvider).gojang(),
);

final oebakProvider = FutureProvider(
  (ref) => ref.read(dormRepositoryProvider).oebak(),
);
