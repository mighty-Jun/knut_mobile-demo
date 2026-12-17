import 'package:flutter_riverpod/flutter_riverpod.dart';


class Semester {
  const Semester({
    required this.year,
    required this.hakgi,
    required this.hakgiNm,
    required this.jucha,
  });

  final String year;
  final String hakgi;
  final String hakgiNm;
  final int jucha;

  String get label => '$year $hakgiNm';
  String get key => '$year-$hakgi';

  /// 학기 선택 UI 용 — 3=하계계절학기, 4=동계계절학기.
  bool get isSeason => hakgi == '3' || hakgi == '4';

  // `key`(년도-학기)만으로 같다고 본다. family provider 캐시 키로 쓰이므로
  // 값이 같으면 반드시 같은 provider 를 가리켜야 한다(`jucha`·`hakgiNm` 은
  // 조회 시점마다 값이 달라질 수 있는 부가정보라 동등성에서 뺀다).
  @override
  bool operator ==(Object other) => other is Semester && other.key == key;

  @override
  int get hashCode => key.hashCode;

  Map<String, dynamic> toJson() => {
    'year': year,
    'hakgi': hakgi,
    'hakgiNm': hakgiNm,
    'jucha': jucha,
  };

  factory Semester.fromJson(Map<String, dynamic> j) => Semester(
    year: '${j['year'] ?? ''}',
    hakgi: '${j['hakgi'] ?? ''}',
    hakgiNm: '${j['hakgiNm'] ?? ''}',
    jucha: int.tryParse('${j['jucha'] ?? 1}') ?? 1,
  );
}

/// 현재 학기/주차. 데모판은 오늘 날짜로 정한다(3~8월 1학기, 9~2월 2학기).
final currentSemesterProvider = FutureProvider<Semester>(
  (ref) async => demoSemesterFor(DateTime.now()),
);

/// [now] 가 속한 학기와 주차(개강일부터 센 주, 1~16).
Semester demoSemesterFor(DateTime now) {
  final first = now.month >= 3 && now.month <= 8;
  final year = now.month <= 2 ? now.year - 1 : now.year;
  final start = first ? DateTime(year, 3, 2) : DateTime(year, 9, 1);
  final weeks = now.difference(start).inDays ~/ 7 + 1;
  return Semester(
    year: '$year',
    hakgi: first ? '1' : '2',
    hakgiNm: first ? '1학기' : '2학기',
    jucha: weeks.clamp(1, 16),
  );
}
