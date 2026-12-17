import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:knut_mobile/data/bus/bus_client.dart';
import 'package:knut_mobile/data/bus/bus_models.dart';

/// 2026-10-06 에 충주시 BIS 에서 받은 실응답(test/fixtures/bus)을 되돌려 주는 가짜 서버.
class BusFixtureAdapter implements HttpClientAdapter {
  final dir = Directory('test/fixtures/bus');

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final q = options.queryParameters;
    final String name;
    switch (options.path) {
      case '/bus/getRouteList':
        name = 'route_list.json';
      case '/bus/getBusTimeTable':
        name = 'timetable_${q['routeId']}.json';
      case '/bus/getBusStopOnRouteList':
        name = 'stops_${q['routeId']}.json';
      case '/bus/getRouteStationTimetable':
        name = 'trip_${q['routeId']}_${q['allocOrd']}.json';
      default:
        throw StateError('픽스처 없음: ${options.path}');
    }
    final body = await File('${dir.path}/$name').readAsString();
    return ResponseBody.fromString(
      body,
      200,
      headers: {
        Headers.contentTypeHeader: ['application/json'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<BusSchedule> loadBusFixtureSchedule() => BusClient(
  dio: Dio(BaseOptions(responseType: ResponseType.plain))
    ..httpClientAdapter = BusFixtureAdapter(),
).fetchSchedule();
