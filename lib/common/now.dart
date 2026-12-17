import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 화면 확인용으로 "지금"을 고정할 때만 쓴다. 평소에는 반드시 `null`.
/// 예: `DateTime(2026, 9, 9, 10)` 휴강 · `DateTime(2026, 9, 11, 17)` 보강 뒤 월요일.
const DateTime? debugNowOverride = null;

DateTime knutNow() => debugNowOverride ?? DateTime.now();

/// 1분마다 "지금"을 다시 알린다 — 시간표 현재 시각 표시, 홈 다음 수업 전환 등에 공용.
final minuteTickProvider = StreamProvider<DateTime>((ref) async* {
  yield knutNow();
  yield* Stream.periodic(const Duration(minutes: 1), (_) => knutNow());
});
