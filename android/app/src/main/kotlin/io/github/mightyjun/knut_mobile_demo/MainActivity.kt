package io.github.mightyjun.knut_mobile_demo

import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// local_auth(앱 잠금 지문 인증)는 FragmentActivity 가 필요하다.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 다른 앱 열기 (lib/core/external_app.dart).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "knut/external_app")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "open" -> {
                        val pkg = call.argument<String>("package")
                        if (pkg.isNullOrBlank()) {
                            result.error("ARG", "package 가 없습니다", null)
                        } else {
                            result.success(openAppOrStore(pkg))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    /// 설치돼 있으면 앱("app"), 아니면 플레이 스토어("store"), 둘 다 안 되면 "none".
    /// 설치 여부가 보이려면 매니페스트 <queries> 에 패키지가 선언돼 있어야 한다.
    private fun openAppOrStore(pkg: String): String {
        packageManager.getLaunchIntentForPackage(pkg)?.let {
            startActivity(it.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            return "app"
        }
        val storeUris = listOf(
            "market://details?id=$pkg",
            "https://play.google.com/store/apps/details?id=$pkg",
        )
        for (uri in storeUris) {
            try {
                startActivity(
                    Intent(Intent.ACTION_VIEW, Uri.parse(uri))
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                )
                return "store"
            } catch (e: ActivityNotFoundException) {
                // 플레이 스토어가 없는 기기 → 웹 주소로
            }
        }
        return "none"
    }
}
