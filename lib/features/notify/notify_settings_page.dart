import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/notify/notify_settings.dart';
import '../shell/app_shell.dart';
import 'local_notifier.dart';

/// 더보기 › 알림 설정.
class NotifySettingsPage extends ConsumerStatefulWidget {
  const NotifySettingsPage({super.key});

  @override
  ConsumerState<NotifySettingsPage> createState() => _NotifySettingsPageState();
}

class _NotifySettingsPageState extends ConsumerState<NotifySettingsPage> {
  /// Android 14+ "알람 및 리마인더" 허용 여부. 설정 화면에서 돌아오면 다시 본다.
  bool _exactOk = true;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _checkExact();
    _lifecycle = AppLifecycleListener(onResume: _checkExact);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _checkExact() async {
    final ok = await LocalNotifier.instance.canScheduleExact();
    if (mounted && ok != _exactOk) setState(() => _exactOk = ok);
    if (ok) ref.invalidate(notificationPlanProvider); // 느슨한 예약을 제시각으로 갈아 끼우게
  }

  /// 켤 때만 권한을 묻는다. 거절하면 켜지 않는다.
  Future<void> _update(
    NotifySettings current,
    NotifySettings next, {
    bool turningOn = false,
  }) async {
    if (turningOn) {
      final ok = await LocalNotifier.instance.requestPermission();
      if (!ok) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('알림 권한이 꺼져 있어요. 휴대폰 설정에서 허용해 주세요.')),
          );
        }
        return;
      }
    }
    await ref.read(notifySettingsProvider.notifier).save(next);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(notifySettingsProvider);
    final s = async.valueOrNull;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: const KnutAppBar(title: '알림 설정'),
      body: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 32),
              children: [
                _SectionHeader(
                  title: '데일리 브리핑',
                  description:
                      '수업이 있는 날 하루에 한 번 알려드려요.\n'
                      '휴강·보강·휴일을 반영해요.',
                ),
                _ToggleWithChoices(
                  title: '오늘의 일정',
                  value: s.todayBriefingHour,
                  choices: NotifySettings.todayHours,
                  label: (h) => '오전 $h시',
                  onToggle: (on) => _update(
                    s,
                    s.withToday(on ? NotifySettings.defaultTodayHour : null),
                    turningOn: on,
                  ),
                  onChoose: (h) => _update(s, s.withToday(h)),
                ),
                _ToggleWithChoices(
                  title: '내일의 일정',
                  value: s.tomorrowBriefingHour,
                  choices: NotifySettings.tomorrowHours,
                  label: (h) => '오후 ${h - 12}시',
                  onToggle: (on) => _update(
                    s,
                    s.withTomorrow(
                      on ? NotifySettings.defaultTomorrowHour : null,
                    ),
                    turningOn: on,
                  ),
                  onChoose: (h) => _update(s, s.withTomorrow(h)),
                ),
                const Divider(height: 32),
                const _SectionHeader(
                  title: '수업',
                  description: '수업 시작 전에 시간과 장소를 알려드려요.',
                ),
                _ToggleWithChoices(
                  title: '수업 시작 전 알림',
                  value: s.classReminderMinutes,
                  choices: NotifySettings.reminderChoices,
                  label: (m) => '$m분 전',
                  onToggle: (on) async {
                    await _update(
                      s,
                      s.withReminder(
                        on ? NotifySettings.defaultReminderMinutes : null,
                      ),
                      turningOn: on,
                    );
                    if (on) await _checkExact();
                  },
                  onChoose: (m) => _update(s, s.withReminder(m)),
                ),
                // 허용이 없으면 시스템이 알람을 몰아서 울린다. 실기에서 8시 브리핑의
                // 허용 오차가 +1시간으로 잡혔다(dumpsys alarm window=+1h). 브리핑도
                // 해당하므로 알림이 하나라도 켜져 있으면 보인다.
                if (s.anyOn &&
                    !_exactOk &&
                    defaultTargetPlatform == TargetPlatform.android)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                    child: Card(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: ListTile(
                        leading: const Icon(Icons.schedule),
                        title: const Text('알림이 최대 1시간까지 늦게 올 수 있어요'),
                        subtitle: const Text(
                          '휴대폰 설정에서 "알람 및 리마인더"를 허용하면 '
                          '정확한 시각에 알려드려요.',
                        ),
                        trailing: TextButton(
                          onPressed: LocalNotifier.instance.requestExact,
                          child: const Text('허용하기'),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.description});
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 켜기/끄기 토글. 켜져 있으면 아래에 시각(분) 선택 칩을 보인다.
class _ToggleWithChoices extends StatelessWidget {
  const _ToggleWithChoices({
    required this.title,
    required this.value,
    required this.choices,
    required this.label,
    required this.onToggle,
    required this.onChoose,
  });

  final String title;
  final int? value;
  final List<int> choices;
  final String Function(int) label;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onChoose;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SwitchListTile(
          title: Text(title),
          subtitle: v == null ? const Text('받지 않음') : Text(label(v)),
          value: v != null,
          onChanged: onToggle,
        ),
        if (v != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final c in choices)
                  ChoiceChip(
                    label: Text(label(c)),
                    selected: c == v,
                    onSelected: (_) => onChoose(c),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
