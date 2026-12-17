import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 캐시 DB 암호 키. OS 보안 저장소(Android Keystore / iOS Keychain)에만 둔다.
///
/// 키를 잃으면(앱 데이터 복원 등) DB 를 못 여는데, 캐시라 지우고 새로 받으면 된다
/// ([openAppDb] 가 처리).
class CacheKeyStore {
  CacheKeyStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.first_unlock_this_device,
            ),
          );

  final FlutterSecureStorage _storage;

  static const _kKey = 'knut.cacheDbKey';

  /// 32바이트 난수의 16진 문자열(64자). 없으면 만든다.
  Future<String> readOrCreate() async {
    final saved = await _storage.read(key: _kKey);
    if (saved != null && saved.length == 64) return saved;
    final rnd = Random.secure();
    final key = List.generate(
      32,
      (_) => rnd.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await _storage.write(key: _kKey, value: key);
    return key;
  }
}
