/// 앱이 접속하는 공개 주소. 데모판은 로그인이 필요한 학교 시스템에 접속하지 않는다.
class KnutUrls {
  const KnutUrls._();

  /// 학교 홈페이지. 학사일정 JSON 이 여기 있다(로그인 없이 공개).
  static const homepage = 'https://www.ut.ac.kr';

  /// 충주시 버스정보시스템(BIS). 학교 시스템이 아니다 — 로그인 없는 공개 JSON.
  /// 서버가 중간 인증서를 안 보내 번들 인증서가 필요하다(`BusClient`).
  static const bis = 'https://its.chungju.go.kr/bis';
}

/// 공개 주소에 요청할 때 쓰는 User-Agent. 평범한 모바일 브라우저 값이다.
const knutUserAgent =
    'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) '
    'Chrome/140.0 Mobile Safari/537.36';
