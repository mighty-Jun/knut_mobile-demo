import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/core/lock/app_lock.dart';

void main() {
  group('PIN', () {
    test('4자리 숫자만', () {
      expect(LockPolicy.isValidPin('0123'), isTrue);
      for (final bad in ['', '123', '12345', '12a4', ' 123']) {
        expect(LockPolicy.isValidPin(bad), isFalse, reason: bad);
      }
    });

    test('해시 — 같은 솔트면 같고, 솔트가 다르면 다르다', () {
      expect(hashPin('1234', 'salt'), hashPin('1234', 'salt'));
      expect(hashPin('1234', 'salt'), isNot(hashPin('1235', 'salt')));
      expect(hashPin('1234', 'a'), isNot(hashPin('1234', 'b')));
      expect(newPinSalt(), isNot(newPinSalt()));
    });
  });

  group('실패 제한', () {
    final t0 = DateTime(2026, 9, 14, 10);

    test('5번 틀리면 30초 막고, 지나면 풀린다', () {
      var a = const PinAttempts();
      for (var i = 0; i < 4; i++) {
        a = a.fail(t0);
        expect(a.isBlocked(t0), isFalse);
      }
      expect(a.remaining, 1);
      a = a.fail(t0);
      expect(a.isBlocked(t0), isTrue);
      expect(a.isBlocked(t0.add(const Duration(seconds: 29))), isTrue);
      expect(a.isBlocked(t0.add(const Duration(seconds: 30))), isFalse);
      expect(a.remaining, LockPolicy.maxAttempts); // 막히면 횟수는 새로 센다
    });
  });

  group('다시 잠금', () {
    final t0 = DateTime(2026, 9, 14, 10);

    test('1분 넘게 나가 있었을 때만', () {
      expect(LockPolicy.shouldRelock(null, t0), isFalse);
      expect(
        LockPolicy.shouldRelock(t0, t0.add(const Duration(seconds: 59))),
        isFalse,
      );
      expect(
        LockPolicy.shouldRelock(t0, t0.add(const Duration(minutes: 1))),
        isTrue,
      );
    });
  });

  group('1단계 — 막는 화면', () {
    test('통정시 메뉴 화면만 막는다', () {
      for (final p in [
        '/catalog',
        '/sugang/limit',
        '/sugang/hyubogang',
        '/dorm/oebak',
        '/janghak/ilji',
      ]) {
        expect(LockPolicy.isTisMenuLocation(p), isTrue, reason: p);
      }
      for (final p in [
        '/academic', // 탭 자체는 탭 자리에서 잠금 화면
        '/home',
        '/timetable',
        '/attend',
        '/syllabus',
        '/student-id',
        '/more',
        '/catalogx',
      ]) {
        expect(LockPolicy.isTisMenuLocation(p), isFalse, reason: p);
      }
    });
  });
}
