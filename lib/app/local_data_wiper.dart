import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../core/cache/cache_providers.dart';
import '../features/notify/local_notifier.dart';

/// 기기에 남은 앱 데이터(알림 예약, 받은 파일, 캐시 DB)를 지운다.
/// 데모판에서는 더보기 › "데모 데이터 초기화"가 이걸 부른다.
class LocalDataWiper {
  LocalDataWiper(this._ref);
  final Ref _ref;

  /// 단계마다 실패해도 나머지는 계속 지운다.
  Future<void> wipe() async {
    await _step('알림', LocalNotifier.instance.cancelAll);
    await _step('파일', purgeDownloads);
    await _step('캐시 DB', () => _ref.read(appDbProvider).wipeUserData());
  }

  Future<void> _step(String name, Future<void> Function() body) async {
    try {
      await body();
    } catch (e) {
      if (kDebugMode) debugPrint('[wipe] $name 실패: $e');
    }
  }
}

/// 받아서 외부 앱으로 연 파일. 열어 본 뒤엔 쓸 일이 없으니 앱을 켤 때 지운다.
Future<void> purgeDownloads() async {
  final tmp = (await getTemporaryDirectory()).path;
  for (final name in const ['deungrok', 'library']) {
    final d = Directory(p.join(tmp, name));
    if (d.existsSync()) await d.delete(recursive: true);
  }
}

final localDataWiperProvider = Provider<LocalDataWiper>(LocalDataWiper.new);
