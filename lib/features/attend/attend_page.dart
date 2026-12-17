import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/demo/demo_profile.dart';
import '../../data/attend/attend_models.dart';
import '../../data/attend/attend_repository.dart';
import '../../data/attend/attend_snapshot_repository.dart';
import '../../data/attend/attend_summary.dart';
import '../../data/semester/semester.dart';
import '../shell/app_shell.dart';

/// 전자출결 — 강좌 선택 → 회차(강의세션) 목록에서 선택 → 인증번호 제출.
/// 기본 선택은 "지금에 가장 가까운 회차", 지난 회차도 돌아가서 볼 수 있다.
/// 열려 있는 동안 25초마다 회차 목록을 새로고침해 새 출결(2교시 등)을 반영한다.
class AttendPage extends ConsumerStatefulWidget {
  const AttendPage({super.key, this.gwamokCd});

  final String? gwamokCd;

  @override
  ConsumerState<AttendPage> createState() => _AttendPageState();
}

class _AttendPageState extends ConsumerState<AttendPage> {
  final _injeung = TextEditingController();

  bool _loading = true;
  String? _error;
  List<AttendCourse> _courses = const [];
  AttendCourse? _course;
  List<AttendSession> _sessions = const [];
  String? _pinnedId; // 사용자가 명시적으로 고른 회차

  bool _submitting = false;
  bool _refreshing = false;
  AttendResult? _result;

  /// 오류 화면에 '다시 로그인'을 보일지(전자출결 세션 끊김).
  bool _loginSuggested = false;
  Timer? _tick; // 시간 기반 표시 갱신 (네트워크 X)
  Timer? _poll; // 서버 상태 확인 (수업 시간대에만)

  /// 현재 선택된 회차 (핀 고정된 게 있으면 그것, 없으면 지금에 가장 가까운 것).
  AttendSession? get _session {
    if (_sessions.isEmpty) return null;
    if (_pinnedId != null) {
      final p = _sessions.firstWhereOrNull((s) => s.id == _pinnedId);
      if (p != null) return p;
    }
    return AttendSession.nearest(_sessions);
  }

  @override
  void initState() {
    super.initState();
    _load();
    // 진행 중/다음 회차 계산은 시각만으로 되므로 1분마다 로컬 리렌더.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    // 서버 상태(교수의 인증번호 오픈=INPUT_YN, 새 회차)는 네트워크가 필요.
    // 단, 수업 시간대(±25분)일 때만 20초 폴링 — 그 외엔 낭비라 안 함.
    _poll = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_classWindowActive) _refreshSessions();
    });
  }

  /// 지금이 어떤 회차의 수업 시간대(전후 25분 포함)인가 → 폴링 필요.
  bool get _classWindowActive {
    final now = DateTime.now();
    return _sessions.any((s) {
      if (s.isNow) return true;
      final st = s.startAt;
      return st != null && st.difference(now).inMinutes.abs() <= 25;
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _poll?.cancel();
    _injeung.dispose();
    super.dispose();
  }

  /// 다시 불러온다.
  Future<void> _relogin() async {
    // 옛 세션으로 '진입함' 표시가 남은 클라이언트를 버리고 새로 받는다.
    ref.invalidate(attendClientProvider);
    await _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _loginSuggested = false;
    });
    try {
      final sem = await ref.read(currentSemesterProvider.future);
      final client = ref.read(attendClientProvider);
      final courses = await client.myCourses(sem.year, sem.hakgi);
      final course =
          courses.firstWhereOrNull((c) => c.gwamokCd == widget.gwamokCd) ??
          (courses.length == 1 ? courses.first : null);
      _courses = courses;
      _course = course;
      _sessions = course == null ? const [] : await client.sessions(course);
      unawaited(_saveSnapshot(_sessions));
      if (mounted) setState(() => _loading = false);
    } on AttendException catch (e) {
      // 오류 화면의 '다시 시도'로 재시도한다.
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
          _loginSuggested = true;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$e';
        });
      }
    }
  }

  /// 백그라운드 새로고침 — 화면 유지, 실패/타임아웃해도 조용히 무시.
  Future<void> _refreshSessions() async {
    final course = _course;
    if (course == null || _submitting || _refreshing) return;
    _refreshing = true;
    try {
      final s = await ref
          .read(attendClientProvider)
          .sessions(course)
          .timeout(const Duration(seconds: 20));
      if (mounted) setState(() => _sessions = s);
      unawaited(_saveSnapshot(s));
    } catch (_) {
      // 네트워크 정체/오류 — 다음 폴링에서 재시도
    } finally {
      _refreshing = false;
    }
  }

  /// 조회한 회차로 결석 요약 스냅샷 갱신 (시간표 경고 뱃지용).
  Future<void> _saveSnapshot(List<AttendSession> s) async {
    if (s.isEmpty) return;
    try {
      await ref
          .read(attendSnapshotRepositoryProvider)
          .upsert(CourseAttendance.fromSessions(s));
    } catch (_) {}
  }

  Future<void> _selectCourse(AttendCourse c) async {
    setState(() {
      _course = c;
      _sessions = const [];
      _pinnedId = null;
      _result = null;
      _loading = true;
    });
    try {
      final s = await ref.read(attendClientProvider).sessions(c);
      if (mounted) setState(() => _sessions = s);
      unawaited(_saveSnapshot(s));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final session = _session;
    final code = _injeung.text.trim();
    if (session == null || code.isEmpty) return;
    const hakbeon = DemoProfile.studentId;

    setState(() {
      _submitting = true;
      _result = null;
    });
    try {
      final res = await ref
          .read(attendClientProvider)
          .submit(session: session, injeungNo: code, hakbeon: hakbeon);
      if (!mounted) return;
      setState(() => _result = res);
      if (res.ok) {
        _injeung.clear();
        await _refreshSessions();
      }
    } catch (e) {
      if (mounted) {
        setState(
          () => _result = AttendResult(ok: false, name: '', message: '$e'),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const KnutAppBar(title: '전자출결'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? _ErrorView(
              message: _error!,
              onRetry: _load,
              onLogin: _loginSuggested ? _relogin : null,
            )
          : RefreshIndicator(
              onRefresh: _refreshSessions,
              child: _content(context),
            ),
    );
  }

  Widget _content(BuildContext context) {
    final theme = Theme.of(context);
    final session = _session;
    final canInput =
        session != null &&
        session.inputable &&
        !session.recorded &&
        !_submitting;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_courses.length > 1) ...[
          DropdownButtonFormField<AttendCourse>(
            initialValue: _course,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: '강좌',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final c in _courses)
                DropdownMenuItem(
                  value: c,
                  child: Text(
                    '${c.gwamokNm} (${c.professor})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (c) => c == null ? null : _selectCourse(c),
          ),
          const SizedBox(height: 16),
        ],

        if (_course == null)
          const _Hint('출결할 강좌를 선택하세요')
        else if (_sessions.isEmpty)
          const _Hint('강의 회차가 없습니다')
        else ...[
          _SessionStrip(
            sessions: _sessions,
            selectedId: session?.id,
            onPick: (s) => setState(() {
              _pinnedId = s.id;
              _result = null;
            }),
          ),
          const SizedBox(height: 12),
          if (session != null) _SessionCard(course: _course!, session: session),
        ],

        const SizedBox(height: 20),

        if (session != null) ...[
          if (session.recorded)
            _StatusBox(
              icon: Icons.check_circle,
              color: theme.colorScheme.primary,
              text: '이미 출결 처리됨 · ${session.chulgyeolNm}',
            )
          else if (!session.inputable)
            _StatusBox(
              icon: Icons.lock_clock,
              color: theme.colorScheme.onSurfaceVariant,
              text: '지금은 인증번호 입력 기간이 아닙니다',
            )
          else ...[
            TextField(
              controller: _injeung,
              autofocus: true,
              enabled: canInput,
              keyboardType: TextInputType.text,
              autocorrect: false,
              enableSuggestions: false,
              inputFormatters: [LengthLimitingTextInputFormatter(20)],
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge?.copyWith(letterSpacing: 3),
              decoration: const InputDecoration(
                labelText: '인증번호',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: canInput ? _submit : null,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: _submitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('출석 제출'),
            ),
          ],
        ],

        if (_result != null) ...[
          const SizedBox(height: 16),
          _ResultBanner(result: _result!),
        ],
      ],
    );
  }
}

/// 회차(강의세션) 가로 선택 스트립. 선택된 회차로 자동 스크롤.
class _SessionStrip extends StatefulWidget {
  const _SessionStrip({
    required this.sessions,
    required this.selectedId,
    required this.onPick,
  });
  final List<AttendSession> sessions;
  final String? selectedId;
  final void Function(AttendSession) onPick;

  @override
  State<_SessionStrip> createState() => _SessionStripState();
}

class _SessionStripState extends State<_SessionStrip> {
  final _ctrl = ScrollController();

  @override
  void didUpdateWidget(_SessionStrip old) {
    super.didUpdateWidget(old);
    if (old.selectedId != widget.selectedId) _scrollToSelected();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToSelected());
  }

  void _scrollToSelected() {
    final i = widget.sessions.indexWhere((s) => s.id == widget.selectedId);
    if (i < 0 || !_ctrl.hasClients) return;
    const chipW = 92.0;
    final target = (i * chipW - 120).clamp(0.0, _ctrl.position.maxScrollExtent);
    _ctrl.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 같은 날 여러 회차가 있으면 시간까지 표시
    final dayCount = <String, int>{};
    for (final s in widget.sessions) {
      dayCount[s.ganguiDt] = (dayCount[s.ganguiDt] ?? 0) + 1;
    }

    return SizedBox(
      height: 62,
      child: ListView.separated(
        controller: _ctrl,
        scrollDirection: Axis.horizontal,
        itemCount: widget.sessions.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final s = widget.sessions[i];
          return _SessionChip(
            session: s,
            selected: s.id == widget.selectedId,
            showTime: (dayCount[s.ganguiDt] ?? 0) > 1,
            onTap: () => widget.onPick(s),
          );
        },
      ),
    );
  }
}

class _SessionChip extends StatelessWidget {
  const _SessionChip({
    required this.session,
    required this.selected,
    required this.showTime,
    required this.onTap,
  });
  final AttendSession session;
  final bool selected;
  final bool showTime;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final d = session.date;
    final dateLabel = d == null ? session.ganguiDt : '${d.month}/${d.day}';
    final Color dot = session.recorded
        ? scheme.primary
        : session.isNow
        ? scheme.error
        : scheme.outline;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: 84,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? scheme.primaryContainer
              : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? scheme.primary : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(right: 4),
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                Text(
                  '${session.juchaLabel}주',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              showTime
                  ? '$dateLabel ${session.timeRange.split(' ').first}'
                  : dateLabel,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionCard extends StatelessWidget {
  const _SessionCard({required this.course, required this.session});
  final AttendCourse course;
  final AttendSession session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    course.gwamokNm,
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                Chip(
                  label: Text(
                    session.chulgyeolNm.isEmpty ? '미입력' : session.chulgyeolNm,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            const SizedBox(height: 8),
            _row(Icons.event, '${session.juchaLabel}주차 · ${session.dGanguiDt}'),
            _row(Icons.schedule, session.timeRange),
            if (session.hosilCd.isNotEmpty)
              _row(Icons.location_on_outlined, session.hosilCd),
            _row(Icons.person_outline, session.professor),
          ],
        ),
      ),
    );
  }

  Widget _row(IconData i, String t) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 2),
    child: Row(
      children: [
        Icon(i, size: 16),
        const SizedBox(width: 8),
        Expanded(child: Text(t)),
      ],
    ),
  );
}

class _StatusBox extends StatelessWidget {
  const _StatusBox({
    required this.icon,
    required this.color,
    required this.text,
  });
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        Icon(icon, color: color, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(text, style: TextStyle(color: color)),
        ),
      ],
    ),
  );
}

class _ResultBanner extends StatelessWidget {
  const _ResultBanner({required this.result});
  final AttendResult result;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = result.ok ? scheme.primary : scheme.error;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(
            result.ok ? Icons.check_circle : Icons.error_outline,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              result.message,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Center(
      child: Text(
        text,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({
    required this.message,
    required this.onRetry,
    this.onLogin,
  });
  final String message;
  final VoidCallback onRetry;
  final VoidCallback? onLogin;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.how_to_reg_outlined, size: 48),
          const SizedBox(height: 12),
          Text('전자출결을 불러오지 못했습니다\n$message', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          if (onLogin != null) ...[
            FilledButton(onPressed: onLogin, child: const Text('다시 시도')),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
          ] else
            FilledButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    ),
  );
}
