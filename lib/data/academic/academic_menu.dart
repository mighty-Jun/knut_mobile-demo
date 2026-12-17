import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 통합정보시스템(TIS) 메뉴 1건.
class AcademicMenu {
  const AcademicMenu({
    required this.code,
    required this.name,
    required this.category,
    required this.isForm,
    required this.route,
  });

  final String code;
  final String name;
  final String category;

  /// 신청/작성형(저장 있음) 화면.
  final bool isForm;

  /// 앱에 네이티브로 구현된 화면 경로. 없으면 아직 미지원.
  final String? route;

  bool get implemented => route != null;

  factory AcademicMenu.fromJson(Map<String, dynamic> j) {
    final name = '${j['name']}';
    return AcademicMenu(
      code: '${j['cd']}',
      name: name,
      category: '${j['cat']}',
      isForm: j['rw'] == 1,
      route: _routes[name],
    );
  }

  /// 이름 → 네이티브 라우트 매핑 (구현된 것만).
  ///
  /// 여기 없는 화면도 라우트로는 살아 있다. 학사 탭은 **통정시 좌측 메뉴에
  /// 실제로 뜨는 것만** 싣기 때문이다(모바일 통정시 전용 `9020xxx` 제외):
  /// `/attend`(홈에서 진입).
  ///
  /// 개인정보를 다루는 화면(개인정보관리·신상정보·사진변경·등록 3종·장학신청·
  /// 교내근로장학신청)과 학적·성적·졸업·교직·인증 섹션 전체, 강의평가 2종은 앱에서
  /// 뺐다 — 다시 싣지 말 것.
  static const _routes = <String, String>{
    '시간표조회': '/timetable',
    '수강내역조회': '/timetable',
    '강좌개설현황': '/catalog',
    '수강상담내역조회': '/sugang/sangdam',
    '수강가능학점조회': '/sugang/limit',
    '휴보강조회': '/sugang/hyubogang',
    '수강철회신청': '/sugang/cheolhoe',
    '교내근로일지작성': '/janghak/ilji',
    '상담신청': '/haksaeng/sangdam',
    '동아리신설신청': '/haksaeng/dongari-sinseol',
    '동아리가입신청': '/haksaeng/dongari-gaip',
    '카드학생증신청 및 개인정보 동의': '/haksaeng/card',
    '상벌조회': '/dorm/sangbeol',
    '고장신고': '/dorm/gojang',
    '외박신청': '/dorm/oebak',
  };
}

/// TIS 메뉴 카탈로그 (assets/tis_menus.json, 통정시에 뜨는 것 중 앱이 싣는 21개).
final academicMenusProvider = FutureProvider<List<AcademicMenu>>((ref) async {
  final raw = await rootBundle.loadString('assets/tis_menus.json');
  final list = jsonDecode(raw) as List;
  return [
    for (final e in list)
      AcademicMenu.fromJson((e as Map).cast<String, dynamic>()),
  ];
});
