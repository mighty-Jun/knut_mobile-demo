import 'package:flutter_test/flutter_test.dart';
import 'package:knut_mobile/data/semester/semester.dart';

/// `Semester.==`/`hashCode` 는 `year-hakgi`(`key`) 만 본다. 시간표 "다른 학기
/// 보기" 가 `Provider.family<..., Semester>` 로 캐시하므로, 값이 같은데
/// 인스턴스가 다르다는 이유로 다른 provider 로 갈라지면(그리고 `autoDispose`
/// 없이 쌓이면) 같은 학기를 열 때마다 새로 조회하고 provider 가 새는 문제가 된다.
void main() {
  test('year·hakgi 가 같으면 같은 학기 — jucha·hakgiNm 은 무시', () {
    final a = const Semester(year: '2026', hakgi: '2', hakgiNm: '2학기', jucha: 3);
    final b = const Semester(year: '2026', hakgi: '2', hakgiNm: '가을', jucha: 9);
    expect(a, b);
    expect(a.hashCode, b.hashCode);
  });

  test('year 또는 hakgi 가 다르면 다른 학기', () {
    const base = Semester(year: '2026', hakgi: '2', hakgiNm: '2학기', jucha: 1);
    expect(base, isNot(const Semester(year: '2025', hakgi: '2', hakgiNm: '2학기', jucha: 1)));
    expect(base, isNot(const Semester(year: '2026', hakgi: '1', hakgiNm: '1학기', jucha: 1)));
  });

  test('isSeason — 3·4 만 계절학기', () {
    expect(const Semester(year: '2026', hakgi: '1', hakgiNm: '1학기', jucha: 1).isSeason, isFalse);
    expect(const Semester(year: '2026', hakgi: '2', hakgiNm: '2학기', jucha: 1).isSeason, isFalse);
    expect(const Semester(year: '2026', hakgi: '3', hakgiNm: '하계', jucha: 1).isSeason, isTrue);
    expect(const Semester(year: '2026', hakgi: '4', hakgiNm: '동계', jucha: 1).isSeason, isTrue);
  });
}
