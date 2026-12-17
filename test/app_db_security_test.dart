import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/core/cache/app_db.dart';
import 'package:path/path.dart' as p;

/// — 캐시 DB 는 디스크에 평문으로 남지 않는다.
void main() {
  late Directory dir;
  final keyA = 'a' * 64;
  final keyB = 'b' * 64;

  setUp(() async => dir = await Directory.systemTemp.createTemp('knut_db'));
  tearDown(() async {
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  File dbFile() => File(p.join(dir.path, 'knut_cache_v2.sqlite'));

  test('파일에 헤더·내용이 평문으로 보이지 않는다', () async {
    final db = openAppDb(dir, key: () async => keyA);
    await db.putEntry('grades/2000000', '{"GWAMOK_NM":"자료구조"}', '');
    await db.close();

    final bytes = dbFile().readAsBytesSync();
    expect(bytes, isNotEmpty);
    expect(latin1.decode(bytes.take(15).toList()), isNot('SQLite format 3'));
    final text = latin1.decode(bytes);
    expect(text.contains('grades/2000000'), isFalse);
    expect(text.contains(latin1.decode(utf8.encode('자료구조'))), isFalse);

    // 같은 키로는 다시 읽힌다.
    final again = openAppDb(dir, key: () async => keyA);
    expect((await again.getEntry('grades/2000000'))?.payload, contains('자료구조'));
    await again.close();
  });

  test('키가 다르면 지우고 빈 DB 로 새로 시작한다', () async {
    final db = openAppDb(dir, key: () async => keyA);
    await db.putEntry('grades/2000000', '{}', '');
    await db.close();

    final other = openAppDb(dir, key: () async => keyB);
    expect(await other.getEntry('grades/2000000'), isNull);
    await other.putEntry('x', '1', '');
    expect((await other.getEntry('x'))?.payload, '1');
    await other.close();
  });

  test('예전 평문 파일은 지운다', () async {
    final legacy = File(p.join(dir.path, 'knut_cache.sqlite'))
      ..writeAsStringSync('SQLite format 3');
    final db = openAppDb(dir, key: () async => keyA);
    await db.getEntry('x');
    await db.close();
    expect(legacy.existsSync(), isFalse);
  });

  test('로그아웃: 설정만 남기고, 그 전에 시작한 조회는 써 넣지 못한다', () async {
    final db = openAppDb(dir, key: () async => keyA);
    await db.putEntry('grades/2000000', '{}', '');
    await db.putEntry('settings/notify', '{}', '');
    await db.putEntry('ui/academic_view', 'list', '');

    final before = db.epoch;
    await db.wipeUserData();
    await db.putEntry('grades/2000000', '{"late":1}', '', epoch: before);

    expect(await db.getEntry('grades/2000000'), isNull);
    expect(await db.getEntry('settings/notify'), isNotNull);
    expect(await db.getEntry('ui/academic_view'), isNotNull);
    await db.close();
  });
}
