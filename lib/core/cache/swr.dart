import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import 'app_db.dart';
import 'resource.dart';

/// 캐시 신선도 등급.
enum Freshness {
  static_(Duration(days: 7), Duration(days: 30)),
  semi(Duration(hours: 6), Duration(days: 7)),
  dynamic_(Duration(minutes: 15), Duration(days: 1)),
  txn(Duration.zero, Duration(days: 3));

  const Freshness(this.soft, this.hard);
  final Duration soft;
  final Duration hard;
}

/// stale-while-revalidate 스트림.
///
/// 1) 캐시가 있으면 즉시 [ResourceData]  (soft TTL 초과면 `isStale`)
/// 2) stale/강제/없음이면 원격 조회 → 캐시와 해시 비교
///    - 동일: `updatedAt` 만 갱신, UI 이벤트 없음
///    - 변경: 캐시 교체 + [ResourceData] emit
///    - 실패: [ResourceError] (캐시 있으면 동봉 → 계속 표시)
Stream<Resource<T>> swr<T>({
  required AppDb db,
  required String key,
  required Freshness freshness,
  required Future<T> Function() fetch,
  required Object? Function(T) encode,
  required T Function(Object?) decode,
  bool forceRefresh = false,
}) async* {
  CacheEntry? cached;
  try {
    cached = await db.getEntry(key);
  } catch (e) {
    if (kDebugMode) debugPrint('[swr] 캐시읽기 실패 $key: $e');
    cached = null;
  }
  T? cachedValue;
  if (cached != null) {
    try {
      cachedValue = decode(jsonDecode(cached.payload));
    } catch (_) {
      cachedValue = null;
    }
  }

  final age = cached == null
      ? null
      : DateTime.now().difference(cached.updatedAt);
  final isStale = age == null || age > freshness.soft;

  if (cachedValue != null) {
    yield ResourceData(cachedValue, cached!.updatedAt, isStale: isStale);
  } else {
    yield ResourceLoading<T>();
  }

  final needsFetch = cachedValue == null || isStale || forceRefresh;
  if (!needsFetch) return;

  final epoch = db.epoch;
  try {
    final fresh = await fetch();
    final payload = jsonEncode(encode(fresh));
    final hash = md5.convert(utf8.encode(payload)).toString();

    final unchanged =
        cached != null && cached.contentHash == hash && cachedValue != null;
    try {
      if (unchanged) {
        await db.touch(key);
      } else {
        // 조회 중 로그아웃했으면 쓰지 않는다.
        await db.putEntry(key, payload, hash, epoch: epoch);
      }
    } catch (e) {
      if (kDebugMode) debugPrint('[swr] 캐시쓰기 실패 $key: $e');
    }
    yield ResourceData(
      unchanged ? cachedValue as T : fresh,
      DateTime.now(),
      isStale: false,
      // 캐시가 있었는데 내용이 바뀐 경우만 "변경됨" (최초 로드는 제외).
      changed: cached != null && !unchanged,
    );
  } catch (e) {
    // 화면에는 "업데이트 실패"만 뜨므로 원인을 로그로 남긴다.
    if (kDebugMode) {
      debugPrint(
        '[swr] 갱신 실패 $key (캐시 ${cachedValue == null ? '없음' : '있음'}): $e',
      );
    }
    yield ResourceError(e, cachedValue, cached?.updatedAt);
  }
}
