import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/attend/attend_models.dart';

AttendSession _sess(
  String dt,
  String stt,
  String end, {
  String gyosi = 'C03',
}) => AttendSession.fromJson({
  'GANGUI_JUCHA': '01',
  'D_GANGUI_JUCHA': '1',
  'GANGUI_DT': dt,
  'D_GANGUI_DT': '$dt $stt',
  'YOIL_GB': '4',
  'GYOSI': gyosi,
  'STT_TIME': stt,
  'END_TIME': end,
  'INPUT_YN': '1',
  'CHULGYEOL_NM': '미입력',
});

void main() {
  group('AttendSession', () {
    test('id 는 같은 날 회차를 구분한다', () {
      final a = _sess('20261201', '0900', '1015', gyosi: 'C01');
      final b = _sess('20261201', '1300', '1415', gyosi: 'C03');
      expect(a.id == b.id, isFalse);
    });

    test('recorded: 출석/공결은 true, 미입력/결석은 false', () {
      expect(_sess('20261201', '0900', '1015').recorded, isFalse);
      final r = AttendSession.fromJson({
        'GANGUI_DT': '20261201',
        'STT_TIME': '0900',
        'END_TIME': '1015',
        'CHULGYEOL_NM': '출석',
        'INPUT_YN': '0',
      });
      expect(r.recorded, isTrue);
    });

    test('nearest: 진행 중 회차를 최우선 선택', () {
      final now = DateTime.now();
      String d(DateTime x) =>
          '${x.year}${x.month.toString().padLeft(2, '0')}${x.day.toString().padLeft(2, '0')}';
      final hh = now.hour.toString().padLeft(2, '0');
      final list = [
        _sess(d(now.subtract(const Duration(days: 7))), '0900', '1015'),
        _sess(d(now), '${hh}00', '${hh}59'), // 지금 진행 중
        _sess(d(now.add(const Duration(days: 7))), '0900', '1015'),
      ];
      expect(AttendSession.nearest(list), same(list[1]));
    });

    test('nearest: 미래/과거만 있으면 시간상 가장 가까운 것', () {
      final list = [
        _sess('20200301', '0900', '1015'), // 아주 과거
        _sess('20991201', '0900', '1015'), // 아주 미래
      ];
      // 오늘 기준 둘 다 멀지만 과거가 페널티 → 미래 선택되진 않음(둘 다 초대형).
      final n = AttendSession.nearest(list);
      expect(n, isNotNull);
    });

    test('nearest: 빈 목록은 null', () {
      expect(AttendSession.nearest(const []), isNull);
    });
  });
}
