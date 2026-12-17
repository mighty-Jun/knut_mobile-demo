import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' show Database, sqlite3;

part 'app_db.g.dart';

/// 범용 캐시 엔트리. 도메인 리포지토리가 모델을 JSON 으로 직렬화해 보관한다.
/// [contentHash] 로 변경 여부(diff)를 싸게 판별한다.
class CacheEntries extends Table {
  TextColumn get key => text()();
  TextColumn get payload => text()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get contentHash => text().withDefault(const Constant(''))();

  @override
  Set<Column<Object>> get primaryKey => {key};
}

/// 로그아웃해도 남기는 키 — 사람에 딸린 정보가 아닌 앱 설정.
const _keptPrefixes = ['settings/', 'ui/'];

@DriftDatabase(tables: [CacheEntries])
class AppDb extends _$AppDb {
  AppDb(super.e);

  @override
  int get schemaVersion => 1;

  /// [wipeUserData] 마다 올라간다. 지우기 전에 시작한 조회가 지운 뒤에 끝나
  /// 성적 등을 도로 써 넣지 않게, [putEntry] 가 시작 시점 값과 대조한다.
  int get epoch => _epoch;
  int _epoch = 0;

  Future<CacheEntry?> getEntry(String key) =>
      (select(cacheEntries)..where((t) => t.key.equals(key))).getSingleOrNull();

  /// [epoch] 를 주면 그 사이 [wipeUserData] 가 있었을 때 쓰지 않는다.
  Future<void> putEntry(String key, String payload, String hash, {int? epoch}) {
    if (epoch != null && epoch != _epoch) return Future.value();
    return into(cacheEntries).insertOnConflictUpdate(
      CacheEntriesCompanion.insert(
        key: key,
        payload: payload,
        updatedAt: DateTime.now(),
        contentHash: Value(hash),
      ),
    );
  }

  Future<void> touch(String key) =>
      (update(cacheEntries)..where((t) => t.key.equals(key))).write(
        CacheEntriesCompanion(updatedAt: Value(DateTime.now())),
      );

  Future<void> deleteEntry(String key) =>
      (delete(cacheEntries)..where((t) => t.key.equals(key))).go();

  Future<void> deletePrefix(String prefix) =>
      (delete(cacheEntries)..where((t) => t.key.like('$prefix%'))).go();

  Future<void> clearAll() => delete(cacheEntries).go();

  /// 로그아웃: 설정([_keptPrefixes])만 남기고 전부 지운다.
  /// `secure_delete` 가 켜져 있어 지운 페이지도 0 으로 덮인다.
  Future<void> wipeUserData() {
    _epoch++;
    return (delete(cacheEntries)..where(
          (t) => Expression.and([
            for (final prefix in _keptPrefixes) t.key.like('$prefix%').not(),
          ]),
        ))
        .go();
  }
}

/// 암호화된 캐시 DB 를 연다 (SQLite3MultipleCiphers, 키는 [key] 가 보안 저장소에서).
///
/// - 예전 평문 파일 `knut_cache.sqlite` 는 지운다(캐시라 새로 받으면 된다).
/// - 키가 안 맞으면(키 분실·백업 복원) 파일을 지우고 새로 만든다.
/// - 암호화 라이브러리가 아니거나 키를 못 얻으면 **디스크에 평문으로 쓰지 않고**
///   메모리 DB 로 돈다. 앱은 동작하지만 캐시가 재시작 때 사라진다.
AppDb openAppDb(Directory dir, {required Future<String> Function() key}) =>
    AppDb(
      LazyDatabase(() async {
        await _deleteDbFiles(p.join(dir.path, 'knut_cache.sqlite'));
        final path = p.join(dir.path, 'knut_cache_v2.sqlite');
        try {
          final k = await key();
          if (File(path).existsSync() && !_opens(path, k)) {
            _log('키가 맞지 않아 캐시 DB 를 새로 만든다');
            await _deleteDbFiles(path);
          }
          // 여기서 한 번 열어 암호화 빌드인지 확인한다.
          if (!_opens(path, k)) {
            throw StateError('SQLite3MultipleCiphers 가 아니다');
          }
          return NativeDatabase(File(path), setup: (db) => _unlock(db, k));
        } catch (e) {
          _log('암호화 DB 를 열 수 없어 메모리 DB 로 대체: $e');
          await _deleteDbFiles(path);
          return NativeDatabase.memory();
        }
      }),
    );

void _unlock(Database db, String hexKey) {
  // 키 설정은 파일을 읽기 전에 해야 한다. hexKey 는 [0-9a-f] 만이라 따옴표에 안전.
  db.execute("PRAGMA key = '$hexKey';");
  // 평문 SQLite 는 이 함수가 없어 여기서 던진다 — PRAGMA key 는 조용히 무시되므로 꼭 확인.
  db.select('SELECT sqlite3mc_version()');
  // 키가 틀리면 여기서 던진다(file is not a database).
  db.select('SELECT count(*) FROM sqlite_master');
  db.execute('PRAGMA secure_delete = ON;');
}

bool _opens(String path, String hexKey) {
  final db = sqlite3.open(path);
  try {
    _unlock(db, hexKey);
    return true;
  } catch (_) {
    return false;
  } finally {
    db.close();
  }
}

Future<void> _deleteDbFiles(String path) async {
  for (final suffix in const ['', '-journal', '-wal', '-shm']) {
    final f = File('$path$suffix');
    try {
      if (f.existsSync()) await f.delete();
    } catch (_) {}
  }
}

void _log(String m) {
  if (kDebugMode) debugPrint('[cache-db] $m');
}
