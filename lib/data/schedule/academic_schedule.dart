/// 학사일정 한 건. 원천은 학교 홈페이지 `www.ut.ac.kr` 의 학사일정 화면이
/// 부르는 JSON (`/prog/schedule/kor/1/schedule.do`). 로그인이 필요 없다.
///
/// 날짜만 있고 시각은 없다. [end] 는 **포함**이다(하루짜리는 start == end).
class AcademicEvent {
  const AcademicEvent({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
  });

  /// 서버의 `cntNo`.
  final int id;
  final String title;
  final DateTime start;
  final DateTime end;

  bool get isMultiDay => end.isAfter(start);

  /// 휴일로 보이는 일정인지. **색 구분에만 쓰는 추정**이다 — 서버는 휴일
  /// 여부를 주지 않는다. 이름에 기대므로 수업일·신청 판단에 쓰지 말 것.
  bool get isHoliday => _holiday.hasMatch(title);

  static final _holiday = RegExp(
    r'신정|설\s*연휴|삼일절|어린이날|부처님|현충일|광복절|개천절|한글날|성탄절|'
    r'추석|대체\s*휴일|선거|노동절|개교기념일',
  );

  bool covers(DateTime day) => !day.isBefore(start) && !day.isAfter(end);

  bool overlapsMonth(int year, int month) =>
      !end.isBefore(DateTime(year, month)) &&
      !start.isAfter(DateTime(year, month + 1, 0));

  /// 서버 응답 한 행. 날짜를 못 읽으면 null.
  ///
  /// ⚠ **종료일이 시작일보다 앞선 행이 실제로 있다** — 2027 설 연휴가
  /// `2027-02-06 ~ 2027-01-08` 로 온다(월 오타). 원본 화면은 일(日)만 잘라
  /// 쓰니 티가 안 나지만 날짜로 비교하면 한 달짜리 역방향 일정이 된다.
  /// 시작 월에 종료 일을 붙여 보고, 그래도 앞서면 하루짜리로 둔다.
  static AcademicEvent? fromServer(Map<String, dynamic> j) {
    final start = _date(j['startDate']);
    if (start == null) return null;
    var end = _date(j['endDate']) ?? start;
    if (end.isBefore(start)) {
      final guess = DateTime(start.year, start.month, end.day);
      end = guess.isBefore(start) ? start : guess;
    }
    final title = '${j['subject'] ?? ''}'.trim();
    if (title.isEmpty) return null;
    return AcademicEvent(
      id: (j['cntNo'] as num?)?.toInt() ?? 0,
      title: title,
      start: start,
      end: end,
    );
  }

  factory AcademicEvent.fromJson(Map<String, dynamic> j) => AcademicEvent(
    id: (j['id'] as num).toInt(),
    title: j['title'] as String,
    start: _date(j['start'])!,
    end: _date(j['end'])!,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'start': _ymd(start),
    'end': _ymd(end),
  };
}

/// 응답 배열 → 시작일(같으면 종료일) 순. 못 읽는 행은 버린다.
List<AcademicEvent> parseAcademicEvents(List<dynamic> raw) {
  final list = <AcademicEvent>[
    for (final e in raw)
      if (e is Map) ?AcademicEvent.fromServer(e.cast<String, dynamic>()),
  ];
  list.sort((a, b) {
    final s = a.start.compareTo(b.start);
    return s != 0 ? s : a.end.compareTo(b.end);
  });
  return list;
}

/// `9.24(목) ~ 9.26(토)` / 하루짜리는 `9.1(화)`.
String fmtEventRange(AcademicEvent e) {
  String one(DateTime d) => '${d.month}.${d.day}(${weekdayKo(d)})';
  return e.isMultiDay ? '${one(e.start)} ~ ${one(e.end)}' : one(e.start);
}

/// 앞으로의 일정은 `D-n`, 걸쳐 있으면 `오늘`/`진행 중`, 지난 일정은 빈 문자열.
String ddayLabel(AcademicEvent e, DateTime today) {
  final t = DateTime(today.year, today.month, today.day);
  if (t.isBefore(e.start)) return 'D-${e.start.difference(t).inDays}';
  if (e.covers(t)) return e.isMultiDay ? '진행 중' : '오늘';
  return '';
}

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

String weekdayKo(DateTime d) => _weekdays[d.weekday - 1];

DateTime? _date(Object? v) {
  final s = '${v ?? ''}';
  if (s.length < 10) return null;
  final d = DateTime.tryParse(s.substring(0, 10));
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';
