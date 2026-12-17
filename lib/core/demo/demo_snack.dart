import 'package:flutter/material.dart';

/// 데모판에서 빠진 기능(강의계획서 PDF 등)을 눌렀을 때 띄우는 안내.
void showDemoUnsupported(BuildContext context, String feature) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text('$feature은(는) 데모판에서 지원하지 않습니다')),
    );
}
