import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// 다른 회사가 만든 앱으로 넘겨주는 기능 (예: 제증명 = Certpia).
class ExternalApp {
  const ExternalApp({
    required this.name,
    required this.androidPackage,
    required this.iosAppStoreUrl,
  });

  final String name;
  final String androidPackage;
  final String iosAppStoreUrl;

  String get playStoreUrl =>
      'https://play.google.com/store/apps/details?id=$androidPackage';
}

/// 인터넷 증명발급(학교 제증명). 패키지·앱 ID 는 각 스토어 페이지에서 확인했다.
const certpiaApp = ExternalApp(
  name: 'Certpia',
  androidPackage: 'com.certpia.issue',
  iosAppStoreUrl: 'https://apps.apple.com/kr/app/certpia/id928347102',
);

enum ExternalOpenResult {
  /// 설치된 앱을 열었다.
  app,

  /// 스토어 페이지를 열었다.
  store,

  /// 아무것도 못 열었다.
  failed,
}

const _channel = MethodChannel('knut/external_app');

/// 설치돼 있으면 앱을, 아니면 스토어를 연다.
///
/// - Android: 네이티브(`MainActivity`)가 `getLaunchIntentForPackage` 로 설치 여부를
///   보고 앱 또는 플레이 스토어를 연다. 매니페스트 `<queries>` 에 패키지 선언 필수
///   (Android 11+ 는 선언 안 한 앱이 안 보인다).
/// - iOS: 앱마다 URL 스킴이 공개돼 있지 않아 **앱스토어 페이지**로 보낸다.
///   설치돼 있으면 스토어에 '열기' 버튼이 뜬다.
Future<ExternalOpenResult> openExternalApp(ExternalApp app) async {
  try {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final r = await _channel.invokeMethod<String>('open', {
        'package': app.androidPackage,
      });
      return switch (r) {
        'app' => ExternalOpenResult.app,
        'store' => ExternalOpenResult.store,
        _ => ExternalOpenResult.failed,
      };
    }
    final url = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
        ? app.iosAppStoreUrl
        : app.playStoreUrl;
    final ok = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );
    return ok ? ExternalOpenResult.store : ExternalOpenResult.failed;
  } catch (e) {
    if (kDebugMode) debugPrint('[external] ${app.name} 열기 실패: $e');
    return ExternalOpenResult.failed;
  }
}
