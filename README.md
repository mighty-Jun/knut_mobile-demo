# KNUT 모바일 (데모판)

한국교통대학교 스마트모바일 앱 개선 아이디어 리포지토리입니다.
시간표·출결·도서관·시내버스·학사일정처럼 매일 여는 화면을 한 앱에 모으고, 네트워크가 느려도 마지막으로 본 내용이 바로 뜰 수 있도록 구현했습니다.

> **참고**
> - 학교의 공식 앱이 아니고, 학교와 관계없이 만든 개인 프로젝트입니다.
> - 로그인·인증 기능이 없습니다.
> - 학교 서버에 접속하지 않고, 모든 개인 화면은 앱에 들어 있는 예시 데이터("데모 학생")로 동작합니다.
> - 신청·저장 버튼은 눌러도 실제로 처리되지 않습니다.
> - 학사일정(학교 홈페이지 공개 자료)과 시내버스 999번(충주시 버스정보시스템 공개 데이터)만 실제 데이터를 읽습니다.

## 화면

| 홈 | 시간표 | 도서관 |
|---|---|---|
| <img src="screenshots/home.jpg" width="240"> | <img src="screenshots/timetable.jpg" width="240"> | <img src="screenshots/library.jpg" width="240"> |
| **휴보강 조회** | **모바일 학생증 (예시)** | |
| <img src="screenshots/hyubogang.jpg" width="240"> | <img src="screenshots/student_id.jpg" width="240"> | |

## 들어 있는 기능

- **홈**: 다음 수업, 오늘 시간표, 휴강·보강 변경, 시내버스 999번 도착 예정 카드
- **시간표**: 주간 격자, 과목 상세, 학기 전환
- **전자출결**: 강좌·주차 선택, 인증번호 입력 (데모에서는 4자리면 출석 처리된 것으로 보여 줌)
- **학사일정**: 학교 홈페이지의 공개 학사일정을 월별로 정리
- **도서관**: 대출 현황과 반납 기한, 자료 검색, 공지, 열람실 좌석 배치도
- **통합정보 메뉴**: 수강(상담·신청 학점·휴보강·철회), 장학(근로일지), 학생지원(상담·동아리·카드학생증), 생활관(상벌점·고장신고·외박)
- **알림**: 수업 시작 전 알림, 그날 수업 요약 알림, 휴강 반영 (기기 안에서 예약)
- **앱 잠금**: 생체 인증 / PIN

## 구조

```
lib/
  app/        라우터(go_router), 앱 셸, 로컬 데이터 초기화
  core/
    cache/    Drift(SQLite) 캐시 + SWR 헬퍼
    demo/     데모 학생 프로필과 예시 데이터
  data/       기능별 저장소(repository)와 모델
  features/   기능별 화면
test/         단위·위젯 테스트 (122개)
```

- **상태 관리**: Riverpod을 사용해서 구현했습니다. 예시 데이터가 담긴 저장소를 출력합니다.
- **SWR 캐시**: 저장소는 캐시에 있는 값을 먼저 돌려주고 뒤에서 새로 받아 바뀐 경우에만 화면을 갱신합니다. 예시 데이터는 고정되어 있어 실질적으로 동작하지는 않습니다.
- **캐시 암호화**: 캐시 DB는 SQLite3MultipleCiphers로 암호화해 저장하고, 키는 기기 보안 저장소에 둡니다.
  `test/app_db_security_test.dart`가 디스크에 평문이 남지 않는지 확인합니다.
- **알림 계획**: 시간표·휴보강·사용자 설정에서 "언제 무엇을 알릴지"를 순수 함수로 계산하고, 그 결과만 OS 알림에 등록합니다.
  그래서 알림 규칙을 테스트로 고정할 수 있습니다(`test/notification_plan_test.dart`).

## 실행

Flutter 3.x (Dart 3.13 이상)

```bash
flutter pub get
flutter test
flutter run            # 안드로이드 기기·에뮬레이터
flutter run -d windows # 윈도우 데스크톱 (휴대폰 비율 창)
```

## 기술 스택

Flutter · Dart · Riverpod · go_router · Drift(SQLite, sqlite3mc) · Dio · flutter_local_notifications · local_auth · flutter_secure_storage
