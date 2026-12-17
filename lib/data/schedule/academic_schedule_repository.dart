import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/app_config.dart';
import '../../core/cache/cache_providers.dart';
import '../../core/cache/resource.dart';
import '../../core/cache/swr.dart';
import 'academic_schedule.dart';

/// 학사일정 소스 = 학교 홈페이지 JSON.
///
/// 포털 메인·통정시 메인에도 학사일정이 뜨지만 둘 다 로그인 세션이 있어야
/// 한다. 홈페이지는 **무인증 JSON 한 번**(연 단위 약 5KB, 50ms 안팎)이라
/// 가장 싸고 빠르다. 그래서 쿠키가 붙는 공용 dio 를 쓰지 않는다.
///
/// `rdate` 는 원본 화면처럼 `2026-09`(월) 도 되고 `2026`(연) 도 된다.
/// 연 단위로 받아 달을 넘길 때마다 다시 부르지 않는다.
class AcademicScheduleClient {
  AcademicScheduleClient()
    : _dio = Dio(
        BaseOptions(
          baseUrl: KnutUrls.homepage,
          connectTimeout: const Duration(seconds: 10),
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 15),
          // 서버가 JSON 을 text/html 로 보낸다 → 직접 푼다.
          responseType: ResponseType.plain,
          contentType: Headers.formUrlEncodedContentType,
          headers: {'X-Requested-With': 'XMLHttpRequest'},
        ),
      );

  final Dio _dio;

  Future<List<AcademicEvent>> fetchYear(int year) async {
    final r = await _dio.post<String>(
      '/prog/schedule/kor/1/schedule.do',
      data: {'rdate': '$year'},
    );
    final Object? decoded;
    try {
      decoded = jsonDecode(r.data ?? '');
    } on FormatException {
      throw const ScheduleUnavailable('학사일정 응답을 읽지 못했습니다');
    }
    if (decoded is! List) {
      throw const ScheduleUnavailable('학사일정 응답 형식이 바뀌었습니다');
    }
    final events = parseAcademicEvents(decoded);
    if (kDebugMode) debugPrint('[schedule] $year 학사일정 ${events.length}건');
    return events;
  }
}

class ScheduleUnavailable implements Exception {
  const ScheduleUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

/// 학기 중에도 가끔 고쳐지는 표라 6시간(`Freshness.semi`).
class AcademicScheduleRepository {
  AcademicScheduleRepository(this._ref);
  final Ref _ref;

  Stream<Resource<List<AcademicEvent>>> watchYear(
    int year, {
    bool force = false,
  }) {
    final db = _ref.read(appDbProvider);
    final client = _ref.read(academicScheduleClientProvider);
    return swr<List<AcademicEvent>>(
      db: db,
      key: 'schedule/academic/$year',
      freshness: Freshness.semi,
      forceRefresh: force,
      fetch: () => client.fetchYear(year),
      encode: (list) => [for (final e in list) e.toJson()],
      decode: (j) => [
        for (final e in j as List)
          AcademicEvent.fromJson((e as Map).cast<String, dynamic>()),
      ],
    );
  }

  Future<void> refresh(int year) => watchYear(year, force: true).drain<void>();
}

final academicScheduleClientProvider = Provider<AcademicScheduleClient>(
  (_) => AcademicScheduleClient(),
);

final academicScheduleRepositoryProvider = Provider<AcademicScheduleRepository>(
  AcademicScheduleRepository.new,
);

/// 연도별 학사일정. 로그인과 무관해 auth 게이트가 없다.
final academicScheduleProvider =
    StreamProvider.family<Resource<List<AcademicEvent>>, int>((
      ref,
      year,
    ) async* {
      yield* ref.watch(academicScheduleRepositoryProvider).watchYear(year);
    });
