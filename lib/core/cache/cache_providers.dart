import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../security/cache_key_store.dart';
import 'app_db.dart';

/// 앱 전용 저장 디렉터리. main 에서 override 한다.
final appDirProvider = Provider<Directory>(
  (_) => throw UnimplementedError('appDirProvider 를 main 에서 override 해야 한다'),
);

final appDbProvider = Provider<AppDb>((ref) {
  final db = openAppDb(
    ref.watch(appDirProvider),
    key: CacheKeyStore().readOrCreate,
  );
  ref.onDispose(() => db.close());
  return db;
});
