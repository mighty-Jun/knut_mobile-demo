import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/cache_providers.dart';

/// 알림 설정.
///
/// 에브리타임의 데일리 브리핑·수업 알림을 참고했다. 다만 "수신 방법(푸시/받지 않음)"
/// 선택 대신 **켜기/끄기 토글 + 시각**으로 단순화했다(사용자 결정).
/// 각 값이 null 이면 그 알림은 꺼져 있다.
class NotifySettings {
  const NotifySettings({
    this.todayBriefingHour = defaultTodayHour,
    this.tomorrowBriefingHour,
    this.classReminderMinutes,
  });

  /// 오늘 일정 알림 시각 (오전 6~11시). 기본 8시.
  final int? todayBriefingHour;

  /// 내일 일정 알림 시각 (오후 6~11시). 기본 끔.
  final int? tomorrowBriefingHour;

  /// 수업 시작 몇 분 전에 알릴지. 기본 끔.
  final int? classReminderMinutes;

  static const todayHours = [6, 7, 8, 9, 10, 11];
  static const tomorrowHours = [18, 19, 20, 21, 22, 23];
  static const reminderChoices = [5, 10, 15, 20, 30, 45, 60];

  static const defaultTodayHour = 8;

  /// 꺼져 있던 것을 켤 때 처음 고르는 값.
  static const defaultTomorrowHour = 21;
  static const defaultReminderMinutes = 10;

  bool get anyOn =>
      todayBriefingHour != null ||
      tomorrowBriefingHour != null ||
      classReminderMinutes != null;

  NotifySettings withToday(int? hour) => NotifySettings(
    todayBriefingHour: hour,
    tomorrowBriefingHour: tomorrowBriefingHour,
    classReminderMinutes: classReminderMinutes,
  );

  NotifySettings withTomorrow(int? hour) => NotifySettings(
    todayBriefingHour: todayBriefingHour,
    tomorrowBriefingHour: hour,
    classReminderMinutes: classReminderMinutes,
  );

  NotifySettings withReminder(int? minutes) => NotifySettings(
    todayBriefingHour: todayBriefingHour,
    tomorrowBriefingHour: tomorrowBriefingHour,
    classReminderMinutes: minutes,
  );

  Map<String, dynamic> toJson() => {
    'today': todayBriefingHour,
    'tomorrow': tomorrowBriefingHour,
    'reminder': classReminderMinutes,
  };

  /// 저장된 적 없는 키는 기본값, 저장된 null 은 "끔".
  factory NotifySettings.fromJson(Map<String, dynamic> j) => NotifySettings(
    todayBriefingHour: j.containsKey('today')
        ? (j['today'] as num?)?.toInt()
        : defaultTodayHour,
    tomorrowBriefingHour: (j['tomorrow'] as num?)?.toInt(),
    classReminderMinutes: (j['reminder'] as num?)?.toInt(),
  );
}

class NotifySettingsNotifier extends AsyncNotifier<NotifySettings> {
  static const _key = 'settings/notify';

  @override
  Future<NotifySettings> build() async {
    final e = await ref.read(appDbProvider).getEntry(_key);
    if (e == null) return const NotifySettings();
    try {
      return NotifySettings.fromJson(
        (jsonDecode(e.payload) as Map).cast<String, dynamic>(),
      );
    } catch (_) {
      return const NotifySettings();
    }
  }

  Future<void> save(NotifySettings s) async {
    state = AsyncData(s);
    await ref.read(appDbProvider).putEntry(_key, jsonEncode(s.toJson()), '');
  }
}

final notifySettingsProvider =
    AsyncNotifierProvider<NotifySettingsNotifier, NotifySettings>(
      NotifySettingsNotifier.new,
    );
