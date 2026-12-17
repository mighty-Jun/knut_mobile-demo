import '../timetable/class_changes.dart';
import '../timetable/course.dart';
import 'notify_settings.dart';

enum NotificationKind { todayBriefing, tomorrowBriefing, classReminder }

/// 예약할 알림 한 건.
class PlannedNotification {
  const PlannedNotification({
    required this.at,
    required this.kind,
    required this.title,
    required this.body,
  });

  final DateTime at;
  final NotificationKind kind;
  final String title;
  final String body;

  /// 같은 계획을 다시 예약하지 않으려고 비교할 때 쓴다.
  String get signature => '${at.toIso8601String()}|${kind.name}|$title|$body';
}

class _Entry {
  const _Entry(this.name, this.room, this.start, {required this.makeup});
  final String name;
  final String room;
  final int? start;
  final bool makeup;
}

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

String _hm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// [now] 부터 [days] 일 뒤까지 예약할 알림.
///
/// - 휴일([holidayOf])은 알리지 않는다.
/// - 휴강 수업은 빼고, 보강은 넣는다([changesOf] = 휴보강 반영분).
/// - 수업도 휴강도 없는 날(주말 등)은 브리핑하지 않는다.
/// - 이미 지난 시각은 뺀다.
///
/// 백그라운드 갱신이 없으므로 앱을 열 때마다 다시 계산해 예약을 갈아 끼운다.
List<PlannedNotification> planNotifications({
  required DateTime now,
  required NotifySettings settings,
  required List<Course> courses,
  required DayChanges Function(DateTime day) changesOf,
  required String? Function(DateTime day) holidayOf,
  int days = 7,
}) {
  if (!settings.anyOn) return const [];
  final today = DateTime(now.year, now.month, now.day);
  final blocks = buildBlocks(courses);
  final out = <PlannedNotification>[];

  void add(DateTime at, NotificationKind kind, String title, String body) {
    if (at.isAfter(now)) {
      out.add(
        PlannedNotification(at: at, kind: kind, title: title, body: body),
      );
    }
  }

  for (var i = 0; i <= days; i++) {
    final d = DateTime(today.year, today.month, today.day + i);
    if (holidayOf(d) != null) continue;

    final changes = changesOf(d);
    final dayBlocks = blocks.where((b) => b.weekday == d.weekday).toList();
    final cancelled = dayBlocks
        .where((b) => changes.cancelled.contains(b.course.gwamokCd))
        .length;
    final entries = <_Entry>[
      for (final b in dayBlocks)
        if (!changes.cancelled.contains(b.course.gwamokCd))
          _Entry(
            b.course.gwamokNm,
            b.course.room,
            b.startMinutes,
            makeup: false,
          ),
      for (final m in changes.makeups)
        _Entry(m.gwamokNm, m.room, m.startMinutes, makeup: true),
    ]..sort((a, b) => (a.start ?? 1 << 20).compareTo(b.start ?? 1 << 20));
    if (entries.isEmpty && cancelled == 0) continue;

    final title = '${d.month}월 ${d.day}일 (${_weekdays[d.weekday - 1]})';
    String summary(String which) {
      if (entries.isEmpty) return '$which 수업은 모두 휴강이에요';
      final buf = StringBuffer('$which은 수업 ${entries.length}개가 있어요');
      if (cancelled > 0) buf.write(' (휴강 $cancelled개)');
      final first = entries.first;
      if (first.start != null) {
        buf.write(' · 첫 수업 ${_hm(first.start!)} ${first.name}');
      }
      return buf.toString();
    }

    final todayHour = settings.todayBriefingHour;
    if (todayHour != null) {
      add(
        DateTime(d.year, d.month, d.day, todayHour),
        NotificationKind.todayBriefing,
        title,
        summary('오늘'),
      );
    }
    final tomorrowHour = settings.tomorrowBriefingHour;
    if (tomorrowHour != null) {
      add(
        DateTime(d.year, d.month, d.day - 1, tomorrowHour),
        NotificationKind.tomorrowBriefing,
        title,
        summary('내일'),
      );
    }
    final before = settings.classReminderMinutes;
    if (before != null) {
      for (final e in entries) {
        final start = e.start;
        if (start == null) continue;
        final room = e.room.trim();
        add(
          DateTime(
            d.year,
            d.month,
            d.day,
          ).add(Duration(minutes: start - before)),
          NotificationKind.classReminder,
          e.makeup ? '${e.name} (보강)' : e.name,
          room.isEmpty
              ? '${_hm(start)}에 수업이 시작해요'
              : '${_hm(start)}에 $room에서 수업이 시작해요',
        );
      }
    }
  }

  out.sort((a, b) => a.at.compareTo(b.at));
  return out;
}
