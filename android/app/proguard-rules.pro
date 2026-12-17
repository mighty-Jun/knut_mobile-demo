# R8 은 Flutter 릴리즈 빌드에서 기본으로(전체 모드) 돈다. 이 파일은 기본값이
# 하지 않는 것만 덧붙인다.

# 클래스 리패키징: 남은 클래스를 전부 최상위 패키지로 옮긴다. Play Console
# "앱 최적화" 가 지적하는 항목이고, 패키지 경로 문자열이 사라져 DEX 도 준다.
-repackageclasses ''

# flutter_local_notifications 는 예약 알림을 Gson 으로 직렬화해 저장했다가
# 재부팅 후 되살린다. **필드 이름이 그대로 JSON 키**라 난독화되면 이미 저장된
# 알림을 못 읽는다. 이 플러그인만 consumer proguard 규칙이 없다(다른 플러그인은
# 자체 규칙이 자동 적용된다).
-keep class com.dexterous.flutterlocalnotifications.models.** { <fields>; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken
