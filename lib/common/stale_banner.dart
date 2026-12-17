import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/net/connectivity.dart';

/// 조회 화면 상단의 얇은 상태 배너.
///
/// - 오프라인 / 갱신 실패 : 계속 표시
/// - 갱신 확인 중        : 스피너 ("업데이트 확인 중…")
/// - 변경 감지됨          : "갱신 완료" 2초간 표시 후 사라짐
/// - 변경 없음            : 표시 안 함
class StaleBanner extends ConsumerStatefulWidget {
  const StaleBanner({
    super.key,
    required this.updatedAt,
    this.isStale = false,
    this.changed = false,
    this.error,
  });

  final DateTime? updatedAt;
  final bool isStale;
  final bool changed;
  final Object? error;

  @override
  ConsumerState<StaleBanner> createState() => _StaleBannerState();
}

class _StaleBannerState extends ConsumerState<StaleBanner> {
  bool _showDone = false;
  Timer? _doneTimer;

  @override
  void initState() {
    super.initState();
    if (widget.changed) _flashDone();
  }

  @override
  void didUpdateWidget(StaleBanner old) {
    super.didUpdateWidget(old);
    // 변경 감지가 false→true 로 바뀐 순간에만 "갱신 완료" 표시.
    if (widget.changed && !old.changed) _flashDone();
  }

  void _flashDone() {
    _doneTimer?.cancel();
    setState(() => _showDone = true);
    _doneTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _showDone = false);
    });
  }

  @override
  void dispose() {
    _doneTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final online = ref.watch(connectivityProvider).valueOrNull ?? true;

    final (Widget? icon, String? text, Color color) = _content(scheme, online);
    if (text == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      color: color.withValues(alpha: 0.10),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          if (icon != null) ...[icon, const SizedBox(width: 6)],
          Text(text, style: TextStyle(fontSize: 12, color: color)),
        ],
      ),
    );
  }

  (Widget?, String?, Color) _content(ColorScheme s, bool online) {
    if (!online) {
      return (
        Icon(Icons.cloud_off, size: 14, color: s.error),
        '오프라인 · 저장된 데이터',
        s.error,
      );
    }
    if (widget.error != null) {
      return (
        Icon(Icons.cloud_off, size: 14, color: s.error),
        '업데이트 실패 · 저장된 데이터',
        s.error,
      );
    }
    if (widget.isStale) {
      return (
        SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(
            strokeWidth: 1.6,
            color: s.onSurfaceVariant,
          ),
        ),
        '업데이트 확인 중…',
        s.onSurfaceVariant,
      );
    }
    if (_showDone) {
      return (
        Icon(Icons.check_circle, size: 14, color: s.primary),
        '갱신 완료',
        s.primary,
      );
    }
    return (null, null, s.onSurfaceVariant);
  }
}
