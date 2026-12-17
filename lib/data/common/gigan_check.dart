import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/demo/demo_errors.dart';

/// 메뉴별 신청기간 안내.
///
/// 원래 앱은 학교 서버가 만든 안내 문구와 기간 문자열을 그대로 보여줬다.
/// 데모판은 모든 메뉴를 "오늘부터 일주일간 신청 기간"으로 둔다.
class GiganCheck {
  const GiganCheck(this.raw);
  final Map<String, dynamic> raw;

  /// 지금이 신청 기간인가.
  bool get open => '${raw['EOPMUILJEONG_YN'] ?? ''}' == 'Y';

  /// `2026-09-21 ~ 2026-09-23`.
  String get period => '${raw['EOPMU_GIGAN'] ?? ''}';

  /// 기간이 아닐 때 보여줄 안내.
  String get message =>
      '${raw['MSG'] ?? ''}'.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

  String get targetYear => '${raw['JEOKYONG_YEAR'] ?? ''}';
  String get targetHakgi => '${raw['JEOKYONG_HAKGI'] ?? ''}';
}

String _dash(String ymd) =>
    '${ymd.substring(0, 4)}-${ymd.substring(4, 6)}-${ymd.substring(6)}';

final giganCheckProvider = FutureProvider.family<GiganCheck?, String>(
  (ref, String menuCd) => demoDelay(
    GiganCheck({
      'EOPMUILJEONG_YN': 'Y',
      'EOPMU_GIGAN': '${_dash(demoYmd(0))} ~ ${_dash(demoYmd(7))} (데모)',
      'MSG': '',
    }),
  ),
);
