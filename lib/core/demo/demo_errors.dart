/// 데모판에서 신청·저장처럼 서버에 무언가를 보내는 동작을 눌렀을 때 던진다.
/// 화면은 이 메시지를 스낵바로 보여준다.
class DemoReadOnlyException implements Exception {
  const DemoReadOnlyException();

  @override
  String toString() => '데모판에서는 신청·저장이 실제로 처리되지 않습니다';
}

/// 데모 응답이 진짜 네트워크처럼 아주 잠깐 늦게 오게 한다(로딩 표시 확인용).
Future<T> demoDelay<T>(T value) =>
    Future.delayed(const Duration(milliseconds: 250), () => value);

/// 오늘에서 [days] 만큼 떨어진 날을 `yyyyMMdd` 로.
String demoYmd(int days) {
  final d = DateTime.now().add(Duration(days: days));
  return '${d.year.toString().padLeft(4, '0')}'
      '${d.month.toString().padLeft(2, '0')}'
      '${d.day.toString().padLeft(2, '0')}';
}
