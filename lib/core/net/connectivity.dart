import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 현재 인터넷 연결 여부. 오프라인 배너 표시에 사용.
final connectivityProvider = StreamProvider<bool>((ref) async* {
  final c = Connectivity();
  bool online(List<ConnectivityResult> r) =>
      r.any((e) => e != ConnectivityResult.none);
  try {
    yield online(await c.checkConnectivity());
  } catch (_) {
    yield true; // 확인 실패 시 온라인으로 간주 (배너 오탐 방지)
  }
  yield* c.onConnectivityChanged.map(online);
});
