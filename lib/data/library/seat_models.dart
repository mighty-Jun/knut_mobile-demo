/// 열람실 좌석 현황 모델.
///
/// 원래 앱에서는 도서관과 별도인 좌석관리 시스템의 JSON 을 읽었다.
/// 데모판은 같은 모양의 예시 데이터를 쓴다.
///
/// ⚠ `/api/seat/configs` 응답에는 이용 중인 사람의 `user_id`/`user_name`/`phone` 이
/// 들어 있다. **이 앱은 그 필드를 읽지 않는다.** 좌석을 그리는 데 필요한 것은
/// 좌표와 상태뿐이다. 파싱 단계에서 버려서 캐시에도 남지 않게 한다.
library;

int _i(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
String _s(Object? v) => v == null ? '' : '$v';

/// `"0500"` → `"05:00"`. 형식이 다르면 원문 그대로.
///
/// 길이만 보면 안 된다 — `"5:00"` 도 4글자라 `"5::00"` 이 된다. 숫자 4자리일 때만.
final _hhmm = RegExp(r'^\d{4}$');
String fmtHhmm(String v) =>
    _hhmm.hasMatch(v) ? '${v.substring(0, 2)}:${v.substring(2)}' : v;

/// `"#598935"` → `0xFF598935`. 파싱 실패면 null.
int? parseHexColor(String v) {
  final h = v.replaceFirst('#', '').trim();
  if (h.length != 6) return null;
  final n = int.tryParse(h, radix: 16);
  return n == null ? null : 0xFF000000 | n;
}

/// 열람실 하나. `/api/did/rooms` 의 한 행.
class SeatRoom {
  const SeatRoom({
    required this.roomNo,
    required this.name,
    required this.floorName,
    required this.totalCount,
    required this.usageCount,
    required this.remainCount,
    required this.cols,
    required this.rows,
    required this.waitCount,
    required this.openTime,
    required this.closeTime,
  });

  factory SeatRoom.fromJson(Map<String, dynamic> j) => SeatRoom(
    roomNo: _i(j['room_no']),
    name: _s(j['name']),
    floorName: _s(j['floor_name']),
    totalCount: _i(j['total_count']),
    usageCount: _i(j['usage_count']),
    remainCount: _i(j['remain_count']),
    cols: _i(j['cols']),
    rows: _i(j['rows']),
    waitCount: _i(j['wait_cnt']),
    openTime: _s(j['open_time']),
    closeTime: _s(j['close_time']),
  );

  final int roomNo;
  final String name;
  final String floorName;
  final int totalCount;
  final int usageCount;
  final int remainCount;

  /// 좌석 배치 그리드 크기. 좌표는 1-based.
  final int cols;
  final int rows;
  final int waitCount;

  /// `"0500"` 형식.
  final String openTime;
  final String closeTime;

  /// 0.0~1.0. 원본 화면의 이용률(`usage_count / total_count`)과 같은 계산.
  double get usageRate => totalCount == 0 ? 0 : usageCount / totalCount;

  Map<String, dynamic> toJson() => {
    'room_no': roomNo,
    'name': name,
    'floor_name': floorName,
    'total_count': totalCount,
    'usage_count': usageCount,
    'remain_count': remainCount,
    'cols': cols,
    'rows': rows,
    'wait_cnt': waitCount,
    'open_time': openTime,
    'close_time': closeTime,
  };
}

/// 좌석 상태 구분. `/api/seat/types` 의 한 행. 표시색까지 서버가 준다.
///
/// 실측된 `gubun`: 1=이용가(칸막이) · 9=이용불가 · 10=이용중.
class SeatType {
  const SeatType({
    required this.gubun,
    required this.name,
    required this.seatColor,
    required this.baseColor,
  });

  factory SeatType.fromJson(Map<String, dynamic> j) => SeatType(
    gubun: _i(j['gubun']),
    name: _s(j['name']),
    seatColor: _s(j['seat_color']),
    baseColor: _s(j['base_color']),
  );

  final int gubun;
  final String name;

  /// 칸 배경색.
  final String seatColor;

  /// 칸 **글자색**. 이름이 뜻을 배신하는 자리다 — `base_` 가 바탕이 아니라 글자다
  /// (원본 `room.min.js`: `background: seat_color, color: base_color`).
  final String baseColor;

  Map<String, dynamic> toJson() => {
    'gubun': gubun,
    'name': name,
    'seat_color': seatColor,
    'base_color': baseColor,
  };
}

/// 좌석 한 칸. `/api/seat/configs` 의 한 행에서 **개인정보를 뺀** 것.
class Seat {
  const Seat({
    required this.roomNo,
    required this.number,
    required this.x,
    required this.y,
    required this.name,
    required this.seatType,
    required this.useType,
    this.returnMillis = 0,
  });

  /// ⚠ `user_id`/`user_name`/`user_sex`/`user_age`/`phone` 은 의도적으로 읽지 않는다.
  factory Seat.fromJson(Map<String, dynamic> j) => Seat(
    roomNo: _i(j['room_no']),
    number: _i(j['number']),
    x: _i(j['x_pos']),
    y: _i(j['y_pos']),
    name: _s(j['seat_name']),
    seatType: _i(j['seat_type']),
    useType: _i(j['use_type']),
    returnMillis: _i(j['seat_return']),
  );

  final int roomNo;
  final int number;

  /// 1-based 그리드 좌표.
  final int x;
  final int y;

  /// 칸에 찍히는 좌석 번호 문자열.
  final String name;

  /// 좌석 종류. 1 = 일반 좌석.
  final int seatType;

  /// 1 = 이용중, 0 = 비어 있음.
  final int useType;

  /// 반납예정 시각(epoch millis). **[inUse] 일 때만 뜻이 있다.**
  final int returnMillis;

  bool get inUse => useType == 1;

  /// 이 자리가 비는 시각. 비어 있는 좌석이면 null.
  ///
  /// ⚠ 서버는 **빈 좌석에도** `seat_return` 을 채워 보낸다 — 그건 직전 이용자가
  /// 반납한 시각이라 늘 과거다. 실측(2026-09-12 21:39, 제1열람실 300석):
  /// 이용중 12석은 12/12 전부 미래, 빈 288석은 288/288 전부 과거였다.
  /// 그래서 [inUse] 가 아니면 값이 있어도 버린다.
  DateTime? get returnAt => inUse && returnMillis > 0
      ? DateTime.fromMillisecondsSinceEpoch(returnMillis)
      : null;

  /// 이 좌석을 어떤 [SeatType] 으로 그릴지. 원본 `room.min.js` 의 분기 그대로다.
  ///
  /// ```js
  /// 1==b && 1==y ? types[10]      // 이용중
  ///   : 0==b && 1==y ? types[1]   // 이용가능
  ///   : types[y]                  // 그 밖(예: 9 이용불가)
  /// ```
  /// (성별 구분 표시 분기 `types[11]/[12]` 는 이 도서관에 해당 타입이 없어 뺐다.)
  int get typeKey {
    if (seatType == 1) return useType == 1 ? 10 : 1;
    return seatType;
  }

  Map<String, dynamic> toJson() => {
    'room_no': roomNo,
    'number': number,
    'x_pos': x,
    'y_pos': y,
    'seat_name': name,
    'seat_type': seatType,
    'use_type': useType,
    'seat_return': returnMillis,
  };
}

/// 좌석 현황의 **가벼운 쪽** — 열람실 목록과 상태 색 정의.
///
/// 좌석 한 칸 한 칸(`/api/seat/configs`)은 여기 담지 않는다. 전체를 한 번에 받으면
/// 101KB 라 도서관 탭 첫 화면이 그만큼 늦어진다. 원본 화면도 열람실을 고른 뒤에야
/// `room_no` 를 붙여 따로 받는다 → [RoomSeats].
class SeatStatus {
  const SeatStatus({
    required this.libraryName,
    required this.rooms,
    required this.types,
  });

  factory SeatStatus.fromJson(Map<String, dynamic> j) => SeatStatus(
    libraryName: _s(j['library_name']),
    rooms: [
      for (final r in (j['rooms'] as List? ?? []))
        SeatRoom.fromJson((r as Map).cast<String, dynamic>()),
    ],
    types: [
      for (final t in (j['types'] as List? ?? []))
        SeatType.fromJson((t as Map).cast<String, dynamic>()),
    ],
  );

  final String libraryName;
  final List<SeatRoom> rooms;
  final List<SeatType> types;

  int get totalCount => rooms.fold(0, (a, r) => a + r.totalCount);
  int get remainCount => rooms.fold(0, (a, r) => a + r.remainCount);

  Map<int, SeatType> get typeByGubun => {for (final t in types) t.gubun: t};

  SeatRoom? roomOf(int roomNo) {
    for (final r in rooms) {
      if (r.roomNo == roomNo) return r;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'library_name': libraryName,
    'rooms': [for (final r in rooms) r.toJson()],
    'types': [for (final t in types) t.toJson()],
  };
}

/// 열람실 하나의 좌석들. `/api/seat/configs?room_no=N`.
class RoomSeats {
  const RoomSeats({required this.roomNo, required this.seats});

  factory RoomSeats.fromJson(Map<String, dynamic> j) => RoomSeats(
    roomNo: _i(j['room_no']),
    seats: [
      for (final s in (j['seats'] as List? ?? []))
        Seat.fromJson((s as Map).cast<String, dynamic>()),
    ],
  );

  final int roomNo;
  final List<Seat> seats;

  Map<String, dynamic> toJson() => {
    'room_no': roomNo,
    'seats': [for (final s in seats) s.toJson()],
  };

  /// 이용 중인 좌석 가운데 가장 먼저 비는 자리. 전부 비어 있으면 null.
  Seat? get soonestFree {
    Seat? best;
    for (final s in seats) {
      final t = s.returnAt;
      if (t == null) continue;
      if (best == null || t.isBefore(best.returnAt!)) best = s;
    }
    return best;
  }
}

/// `21:52` 처럼 24시간 표기. 날짜가 넘어가면 `내일 01:30`.
String fmtClock(DateTime t, {DateTime? now}) {
  final n = now ?? DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  final hhmm = '${two(t.hour)}:${two(t.minute)}';
  final days = DateTime(t.year, t.month, t.day)
      .difference(DateTime(n.year, n.month, n.day))
      .inDays;
  if (days == 0) return hhmm;
  if (days == 1) return '내일 $hhmm';
  return '${t.month}/${t.day} $hhmm';
}

/// `1시간 20분 남음` / `14분 남음` / 이미 지났으면 `곧 비움`.
String fmtRemain(DateTime t, {DateTime? now}) {
  final m = t.difference(now ?? DateTime.now()).inMinutes;
  if (m <= 0) return '곧 비움';
  if (m < 60) return '$m분 남음';
  final h = m ~/ 60;
  final r = m % 60;
  return r == 0 ? '$h시간 남음' : '$h시간 $r분 남음';
}
