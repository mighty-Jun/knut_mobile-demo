import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/demo/demo_profile.dart';
import '../shell/app_shell.dart';

/// 모바일 학생증 화면의 데모.
///
/// 원래 앱은 학교 학생증 서버가 발급한 QR 을 보여줬다. 데모판은 서버에 접속하지
/// 않으므로, 아무 의미 없는 문자열로 만든 QR 과 "학생증 예시" 표기만 보여준다.
class StudentIdPage extends StatelessWidget {
  const StudentIdPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: const KnutAppBar(title: '모바일 학생증', showStudentId: false),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '학생증 예시',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.all(16),
                color: Colors.white,
                child: QrImageView(
                  data: 'DEMO-STUDENT-ID-EXAMPLE',
                  size: 220,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '${DemoProfile.name} · 실제 학생증이 아닙니다',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
