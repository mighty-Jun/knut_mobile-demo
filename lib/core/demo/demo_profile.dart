/// 데모판의 가상 사용자. 실제 학생 정보가 아니다.
///
/// 원래 앱은 학교 계정으로 로그인해 받은 세션에서 학번을 읽었다. 데모판에는
/// 로그인이 없으므로 모든 화면이 이 값을 쓴다.
class DemoProfile {
  const DemoProfile._();

  static const name = '데모 학생';
  static const studentId = '2026000000';
  static const dept = '컴퓨터공학과';
}
