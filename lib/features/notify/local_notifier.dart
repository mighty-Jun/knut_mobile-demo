import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/cache/app_db.dart';
import '../../core/cache/cache_providers.dart';
import '../../data/notify/notification_plan.dart';
import '../../data/notify/notify_settings.dart';
import '../../data/schedule/academic_schedule.dart';
import '../../data/schedule/academic_schedule_repository.dart';
import '../../data/timetable/class_changes.dart';
import '../../data/timetable/timetable_repository.dart';
import '../home/today_changes.dart';

/// 로컬 알림 (서버 푸시 없음).
///
/// 앱이 7일치 알림을 계산해 폰에 **예약**해 둔다. 백그라운드 갱신은 아직 없으므로
/// 앱을 열 때마다 다시 계산해 갈아 끼운다 — 7일 넘게 앱을 안 열면 알림이 끊긴다.
class LocalNotifier {
  LocalNotifier._();
  static final instance = LocalNotifier._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  String? _lastSignature;

  /// iOS 는 예약 알림을 64개까지만 들고 있는다.
  static const _iosLimit = 60;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'schedule',
      '수업·일정',
      channelDescription: '오늘·내일 일정과 수업 시작 전 알림',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
  );

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // 권한은 앱이 정한 때(설정에서 켤 때·처음 한 번) 따로 묻는다.
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
    _ready = true;
  }

  /// 알림 권한 요청. 허용이면 true.
  Future<bool> requestPermission() async {
    await init();
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _ios;
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            sound: true,
            badge: true,
          ) ??
          false;
    }
    return false;
  }

  /// 기본값(오늘 일정 8시)이 켜져 있으니 **처음 한 번은** 앱이 먼저 묻는다.
  Future<void> askPermissionOnce(AppDb db) async {
    const key = 'settings/notify_asked';
    if (await db.getEntry(key) != null) return;
    await db.putEntry(key, '1', '');
    await requestPermission();
  }

  /// Android 14+ 는 사용자가 "알람 및 리마인더"를 허용해야 제시각 알림이 된다.
  Future<bool> canScheduleExact() async {
    await init();
    return await _android?.canScheduleExactNotifications() ?? true;
  }

  /// 시스템 설정 화면으로 보낸다.
  Future<void> requestExact() async {
    await init();
    await _android?.requestExactAlarmsPermission();
  }

  /// 앞선 [apply] 가 끝난 뒤에 다음 것을 돌린다.
  Future<void> _queue = Future.value();

  /// 계획을 예약에 반영한다. 직전에 반영한 계획과 같으면 건너뛴다.
  ///
  /// 계획이 연달아 바뀌면(휴보강·학사일정이 차례로 도착) 호출이 겹친다. 겹친 채
  /// 돌면 둘 다 "직전과 다르다"고 보고 지우기·예약을 동시에 하므로(실기 로그에서
  /// 두 번 예약됨) **한 줄로 세운다.**
  Future<int> apply(List<PlannedNotification> plan, {bool force = false}) {
    final run = _queue.then((_) => _apply(plan, force: force));
    _queue = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<int> _apply(
    List<PlannedNotification> plan, {
    bool force = false,
  }) async {
    await init();
    final list = defaultTargetPlatform == TargetPlatform.iOS
        ? plan.take(_iosLimit).toList()
        : plan;
    final sig = list.map((p) => p.signature).join('\n');
    if (!force && sig == _lastSignature) return list.length;

    await _plugin.cancelAllPendingNotifications();
    final mode = await canScheduleExact()
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    var id = 1;
    for (final p in list) {
      await _plugin.zonedSchedule(
        id: id++,
        scheduledDate: tz.TZDateTime.from(p.at, tz.local),
        notificationDetails: _details,
        androidScheduleMode: mode,
        title: p.title,
        body: p.body,
      );
    }
    _lastSignature = sig;
    if (kDebugMode) {
      debugPrint(
        '[notify] 예약 ${list.length}건 (${mode.name})'
        '${list.isEmpty ? '' : ' · 첫 ${list.first.at} ${list.first.title}'}',
      );
    }
    return list.length;
  }

  /// 로그아웃: 예약·표시된 알림을 모두 지운다(과목명·강의실이 들어 있다).
  Future<void> cancelAll() {
    final run = _queue.then((_) async {
      await init();
      await _plugin.cancelAll();
      _lastSignature = null;
    });
    _queue = run.then((_) {}, onError: (_) {});
    return run;
  }

  Future<List<PendingNotificationRequest>> pending() async {
    await init();
    return _plugin.pendingNotificationRequests();
  }

  // ── 개발자 옵션용 ──────────────────────────────────────────────────

  Future<void> showNow(String title, String body) async {
    await init();
    await _plugin.show(
      id: 0,
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

  Future<void> scheduleIn(Duration after, String title, String body) async {
    await init();
    await _plugin.zonedSchedule(
      id: 99999,
      scheduledDate: tz.TZDateTime.now(tz.local).add(after),
      notificationDetails: _details,
      androidScheduleMode: await canScheduleExact()
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
    );
    // 다음 apply 가 같은 계획이어도 다시 예약하게 한다(테스트 알림이 끼었으므로).
    _lastSignature = null;
  }
}

/// 앞으로 7일치 알림 계획. 설정·수강내역이 준비되기 전이면 null.
final notificationPlanProvider = Provider<List<PlannedNotification>?>((ref) {
  final settings = ref.watch(notifySettingsProvider).valueOrNull;
  final courses = ref.watch(coursesProvider).valueOrNull?.value;
  if (settings == null || courses == null) return null;
  final records = ref.watch(hyubogangRecordsProvider).valueOrNull ?? const [];

  final now = DateTime.now();
  final horizon = now.add(const Duration(days: 8));
  final events = <AcademicEvent>[
    for (final y in {now.year, horizon.year})
      ...?ref.watch(academicScheduleProvider(y)).valueOrNull?.value,
  ];
  return planNotifications(
    now: now,
    settings: settings,
    courses: courses,
    changesOf: (d) => buildDayChanges(records: records, day: d),
    holidayOf: (d) {
      for (final e in events) {
        if (e.isHoliday && e.covers(d)) return e.title;
      }
      return null;
    },
  );
});

/// 계획이 바뀔 때마다 예약을 갈아 끼운다. 앱 최상단에서 watch 한다.
final notificationSyncProvider = Provider<void>((ref) {
  var asked = false;
  ref.listen<List<PlannedNotification>?>(notificationPlanProvider, (_, plan) {
    if (plan == null) return;
    unawaited(() async {
      try {
        final settings = ref.read(notifySettingsProvider).valueOrNull;
        if (!asked && (settings?.anyOn ?? false)) {
          asked = true;
          await LocalNotifier.instance.askPermissionOnce(
            ref.read(appDbProvider),
          );
        }
        await LocalNotifier.instance.apply(plan);
      } catch (e) {
        if (kDebugMode) debugPrint('[notify] 예약 실패: $e');
      }
    }());
  }, fireImmediately: true);
});
