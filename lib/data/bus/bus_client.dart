import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../core/app_config.dart';
import 'bus_models.dart';

/// 충주시 버스정보시스템(BIS) 클라이언트. 로그인 없는 공개 JSON.
///
/// 공용 `KnutHttp` 를 쓰지 않는다 — 학교 쪽 쿠키를 시청 서버에 보낼 이유가 없다.
///
/// ⚠ 이 서버는 **중간 인증서를 보내지 않는다**(리프만). 브라우저·Windows 는 AIA 로
/// 보충해서 멀쩡해 보이지만 Android/Dart 는 보충하지 않아 `CERTIFICATE_VERIFY_FAILED`
/// 가 난다. 그래서 Sectigo 중간 인증서(2030-12 만료)를 번들해 이 클라이언트의 신뢰
/// 저장소에만 얹는다. 검증을 끄지는 않는다.
class BusClient {
  BusClient({Dio? dio}) : _injected = dio;

  final Dio? _injected;
  Dio? _dio;

  static const routeName = '999';

  /// 교통대 쪽 노선. 평일 시간표를 쓴다 (주말·공휴일·방학 운휴는 앱이 판단).
  static const _allocWeekday = '1';

  Future<Dio> _client() async {
    if (_injected != null) return _injected;
    final existing = _dio;
    if (existing != null) return existing;

    final pem = await rootBundle.load('assets/certs/sectigo_rsa_dv_ca.pem');
    final context = SecurityContext(withTrustedRoots: true)
      ..setTrustedCertificatesBytes(pem.buffer.asUint8List());
    final dio = Dio(
      BaseOptions(
        baseUrl: KnutUrls.bis,
        connectTimeout: const Duration(seconds: 10),
        sendTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        responseType: ResponseType.plain,
        validateStatus: (s) => s != null && s < 500,
      ),
    );
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () => HttpClient(context: context),
    );
    return _dio = dio;
  }

  /// 시간표를 받는 동안 서버에 동시에 보내는 요청 수.
  ///
  /// 이 서버는 요청 하나가 끝나기까지 2~3초 걸리고(첫 바이트는 0.3초에 오는데도),
  /// 동시에 12개를 보내도 8.5초가 걸릴 만큼 사실상 직렬로 처리한다. 노선 6개가
  /// 각자 6개씩 36개를 한꺼번에 보내면 타임아웃으로 통째로 실패할 수 있어 전체를 묶는다.
  static const _maxInFlight = 6;
  var _inFlight = 0;
  final _waiters = <Completer<void>>[];

  Future<T> _gated<T>(Future<T> Function() task) async {
    while (_inFlight >= _maxInFlight) {
      final c = Completer<void>();
      _waiters.add(c);
      await c.future;
    }
    _inFlight++;
    try {
      return await task();
    } finally {
      _inFlight--;
      if (_waiters.isNotEmpty) _waiters.removeAt(0).complete();
    }
  }

  /// [gated] 가 false 면 대기열을 거치지 않는다 — 실시간 조회가 시간표 갱신 뒤에 줄 서지 않게.
  Future<Map<String, dynamic>> _get(
    String path, [
    Map<String, String> query = const {},
    bool gated = true,
  ]) async {
    final dio = await _client();
    final Response<dynamic> r;
    try {
      Future<Response<dynamic>> call() =>
          dio.get<dynamic>(path, queryParameters: query);
      r = gated ? await _gated(call) : await call();
    } on DioException catch (e) {
      throw BusUnavailable('버스 서버에 닿지 못했습니다 (${e.type.name})');
    }
    final raw = r.data;
    final Object? decoded;
    try {
      decoded = raw is String ? jsonDecode(raw) : raw;
    } on FormatException {
      throw const BusUnavailable('버스 서버 응답을 읽지 못했습니다');
    }
    if (decoded is! Map || decoded['status'] != 'SUCCESS') {
      throw BusUnavailable('버스 서버 오류 (${r.statusCode})');
    }
    return (decoded['data'] as Map?)?.cast<String, dynamic>() ?? const {};
  }

  static List<Map<String, dynamic>> _rows(
    Map<String, dynamic> data,
    String k,
  ) => [
    for (final e in (data[k] as List? ?? const []))
      (e as Map).cast<String, dynamic>(),
  ];

  /// 999번 전 노선의 정류소별 시간표.
  ///
  /// 요청이 많다(노선 6 × (시간표+정류소) + 회차 40여 개). 일주일에 한 번만 받는
  /// 정적 자료라 `Freshness.static_` 로 캐시하고, 동시 요청 수를 제한한다.
  Future<BusSchedule> fetchSchedule() async {
    final routes = _rows(
      await _get('/bus/getRouteList'),
      'resultList',
    ).where((r) => r['routeName'] == routeName).toList();
    if (routes.isEmpty) throw const BusUnavailable('999번 노선을 찾지 못했습니다');

    final stops = <String, BusStop>{};
    final trips = <BusTrip>[];

    final perRoute = await Future.wait([
      for (final r in routes) _fetchRoute('${r['routeId']}'),
    ]);
    for (final p in perRoute) {
      for (final s in p.stops) {
        stops.putIfAbsent(s.id, () => s);
      }
      trips.addAll(p.trips);
    }
    if (trips.isEmpty) throw const BusUnavailable('999번 시간표가 비어 있습니다');
    trips.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

    if (kDebugMode) {
      debugPrint(
        '[bus] 999번 노선 ${routes.length} · 정류소 ${stops.length} · '
        '회차 ${trips.length}',
      );
    }
    return BusSchedule(stops: stops.values.toList(), trips: trips);
  }

  Future<({List<BusStop> stops, List<BusTrip> trips})> _fetchRoute(
    String routeId,
  ) async {
    final results = await Future.wait([
      _get('/bus/getBusTimeTable', {'routeId': routeId}),
      _get('/bus/getBusStopOnRouteList', {'routeId': routeId}),
    ]);
    final tables = _rows(results[0], 'resultList');
    final row = tables.firstWhere(
      (t) => t['busAllocType'] == _allocWeekday,
      orElse: () => tables.isEmpty ? const {} : tables.first,
    );
    if (row.isEmpty) {
      return (stops: const <BusStop>[], trips: const <BusTrip>[]);
    }

    // routesectGroupId 는 routeId 와 다를 수 있고(직행 673 → 272000704)
    // 서버가 뒤에 공백을 붙여 보낸다.
    final group = '${row['routesectGroupId']}'.trim();
    final type = '${row['busAllocType']}';
    final count = int.tryParse('${row['cnt']}') ?? 0;

    final stops = [
      for (final s in _rows(results[1], 'resultList'))
        if (double.tryParse('${s['lat']}') != null &&
            double.tryParse('${s['lng']}') != null)
          BusStop(
            id: '${s['stopId']}',
            name: '${s['stopName']}',
            lat: double.parse('${s['lat']}'),
            lng: double.parse('${s['lng']}'),
          ),
    ];
    final byId = {for (final s in stops) s.id: s};

    final trips = <BusTrip>[];
    await _pool([
      for (var ord = 1; ord <= count; ord++)
        () async {
          final data = await _get('/bus/getRouteStationTimetable', {
            'routeId': routeId,
            'routesectGroupId': group,
            'busAllocType': type,
            'allocOrd': '$ord',
          });
          final trip = _parseTrip(
            routeId,
            ord,
            _rows(data, 'resultList'),
            byId,
          );
          if (trip != null) trips.add(trip);
        },
    ], limit: 6);
    return (stops: stops, trips: trips);
  }

  static BusTrip? _parseTrip(
    String routeId,
    int ord,
    List<Map<String, dynamic>> rows,
    Map<String, BusStop> byId,
  ) {
    final sorted = [...rows]
      ..sort(
        (a, b) => (int.tryParse('${a['stationSeq']}') ?? 0).compareTo(
          int.tryParse('${b['stationSeq']}') ?? 0,
        ),
      );
    final stops = <BusStopTime>[];
    for (final r in sorted) {
      final m = parseHm('${r['routeDepartureTime']}');
      if (m != null) stops.add(BusStopTime('${r['stationId']}', m));
    }
    if (stops.length < 2) return null;

    final first = byId[stops.first.stopId];
    final last = byId[stops.last.stopId];
    final BusDirection dir;
    if (last != null && last.isTerminus) {
      dir = BusDirection.toCampus;
    } else if (first != null && first.isTerminus) {
      dir = BusDirection.fromCampus;
    } else {
      return null; // 학교에 닿지 않는 회차는 이 기능의 대상이 아니다.
    }
    return BusTrip(routeId: routeId, ord: ord, direction: dir, stops: stops);
  }

  /// `HH:MM` → 자정부터의 분. 못 읽으면 null.
  @visibleForTesting
  static int? parseHm(String s) {
    final m = RegExp(r'^(\d{1,2}):(\d{2})').firstMatch(s.trim());
    if (m == null) return null;
    final h = int.parse(m.group(1)!);
    final min = int.parse(m.group(2)!);
    return h * 60 + min;
  }

  /// 정류소 실시간 도착정보에서 999번 줄만. 노선당 1대.
  Future<List<BusLiveArrival>> fetchLive(String stopId) async {
    final data = await _get('/bus/getStopArrivalInfo', {
      'stopId': stopId,
    }, false);
    return [
      for (final r in _rows(data, 'resultList'))
        if (r['routeName'] == routeName)
          BusLiveArrival(
            routeId: '${r['routeId']}',
            seconds: int.tryParse('${r['rtime']}') ?? 0,
            sectionsAway: int.tryParse('${r['rstop']}') ?? 0,
            arrivingNow: '${r['arrivNow']}' == '1',
          ),
    ];
  }

  /// [tasks] 를 최대 [limit] 개씩 동시에.
  static Future<void> _pool(
    List<Future<void> Function()> tasks, {
    required int limit,
  }) async {
    var next = 0;
    Future<void> worker() async {
      while (next < tasks.length) {
        final i = next++;
        await tasks[i]();
      }
    }

    await Future.wait([for (var i = 0; i < limit; i++) worker()]);
  }
}
