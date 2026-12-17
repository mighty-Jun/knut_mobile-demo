import '../../data/library/library_models.dart';
import '../../data/library/seat_models.dart';

/// 도서관 예시 데이터. 책 제목은 실제 있을 법한 일반적인 이름으로 지었다.

String _slash(int days) {
  final d = DateTime.now().add(Duration(days: days));
  return '${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
}

MyLoans demoLoans() => MyLoans(
  loans: [
    Loan(
      regNo: 'EM0001',
      title: '파이썬 데이터 분석 입문',
      callNo: '005.133 데66ㅍ',
      location: '자료실(2층)',
      loanDate: _slash(-7),
      dueDate: _slash(3),
      renewInfo: '0/1',
      renewable: true,
      renewNote: '',
      cid: 'B001',
    ),
    Loan(
      regNo: 'EM0002',
      title: '알고리즘 문제 해결 전략',
      callNo: '005.1 알28ㄱ',
      location: '자료실(2층)',
      loanDate: _slash(-12),
      dueDate: _slash(0),
      renewInfo: '1/1',
      renewable: false,
      renewNote: '연장 완료',
      cid: 'B002',
    ),
  ],
  reserves: [
    LoanReserve(
      title: '처음 배우는 딥러닝',
      reservedAt: _slash(-2),
      expireAt: _slash(5),
      rank: '1',
    ),
  ],
);

const _books = [
  ('B001', '파이썬 데이터 분석 입문', '데모 저자 지음 · 데모출판 · 2024', '005.133 데66ㅍ', '대출중'),
  ('B002', '알고리즘 문제 해결 전략', '데모 저자 지음 · 데모출판 · 2021', '005.1 알28ㄱ', '대출중'),
  ('B003', '처음 배우는 딥러닝', '데모 저자 지음 · 데모출판 · 2023', '004.73 처67ㄷ', '대출가능'),
  ('B004', '데이터베이스 시스템', '데모 저자 지음 · 데모출판 · 2020', '005.74 데68ㄷ', '대출가능'),
  ('B005', '모바일 앱 디자인 패턴', '데모 저자 지음 · 데모출판 · 2022', '005.26 모41ㅁ', '대출가능'),
  ('B006', '통계학 개론', '데모 저자 지음 · 데모출판 · 2019', '310 통15ㅌ', '대출가능'),
  ('B007', '데이터 시각화 실전', '데모 저자 지음 · 데모출판 · 2025', '005.7 데68ㅅ', '정리중'),
];

SearchPage demoSearch(String query, int page) {
  final q = query.trim();
  final hits = [
    for (final b in _books)
      if (q.isEmpty || b.$2.contains(q) || b.$3.contains(q))
        SearchHit(
          cid: b.$1,
          title: b.$2,
          detail: b.$3,
          materialType: '단행본',
          branch: '중앙도서관',
          callNo: b.$4,
          status: b.$5,
        ),
  ];
  return SearchPage(
    query: query,
    page: page,
    totalCount: hits.length,
    hits: page == 1 ? hits : const [],
  );
}

SearchFacets demoFacets(String query) {
  final n = demoSearch(query, 1).totalCount;
  return SearchFacets(
    branches: [FacetOption(label: '중앙도서관', filter: 'branch=01', count: n)],
    types: [FacetOption(label: '단행본', filter: 'type=book', count: n)],
  );
}

BookDetail demoBookDetail(String cid) {
  final b = _books.firstWhere((b) => b.$1 == cid, orElse: () => _books.first);
  return BookDetail(
    cid: cid,
    fields: [
      (label: '서명', value: b.$2),
      (label: '발행사항', value: b.$3),
      (label: '청구기호', value: b.$4),
    ],
    holdings: [
      Holding(
        regNo: 'EM${cid.substring(1)}',
        location: '자료실(2층)',
        callNo: b.$4,
        status: b.$5,
        dueDate: b.$5 == '대출중' ? _slash(3) : '',
      ),
    ],
  );
}

const _notices = [
  ('N5', '[데모] 기말고사 기간 열람실 연장 운영 안내', true, 320),
  ('N4', '[데모] 신착 도서 목록 안내', false, 120),
  ('N3', '[데모] 전자책 서비스 이용 방법', false, 95),
  ('N2', '[데모] 도서관 휴관일 안내', false, 210),
  ('N1', '[데모] 상호대차 신청 방법 변경', false, 64),
];

NoticePage demoNoticePage(int page) => NoticePage(
  page: page,
  lastPage: 1,
  notices: [
    if (page == 1)
      for (final (i, n) in _notices.indexed)
        LibraryNotice(
          articleId: n.$1,
          no: n.$3 ? '공지' : '${_notices.length - i}',
          title: n.$2,
          writer: '도서관',
          date: _slash(-i * 6).replaceAll('/', '.'),
          views: n.$4,
          attachCount: 0,
          pinned: n.$3,
        ),
  ],
);

NoticeDetail demoNoticeDetail(String id) {
  final n = _notices.firstWhere((n) => n.$1 == id, orElse: () => _notices.first);
  return NoticeDetail(
    articleId: id,
    title: n.$2,
    writer: '도서관',
    date: _slash(0).replaceAll('/', '.'),
    views: '${n.$4}',
    blocks: const [
      NoticeText('데모판의 예시 공지입니다.'),
      NoticeText('실제 도서관 공지가 아니며, 화면 구성을 보여주기 위해 만든 글입니다.'),
    ],
    attachments: const [],
  );
}

// ── 열람실 좌석 ────────────────────────────────────────────────

const _rooms = [(1, '제1열람실', '3층', 12, 8), (2, '제2열람실', '3층', 10, 6)];

SeatStatus demoSeatStatus() => SeatStatus(
  libraryName: '데모 중앙도서관',
  rooms: [
    for (final r in _rooms)
      () {
        final seats = demoRoomSeats(r.$1).seats;
        final used = seats.where((s) => s.inUse).length;
        return SeatRoom(
          roomNo: r.$1,
          name: r.$2,
          floorName: r.$3,
          totalCount: seats.length,
          usageCount: used,
          remainCount: seats.length - used,
          cols: r.$4,
          rows: r.$5,
          waitCount: 0,
          openTime: '07:00',
          closeTime: '23:00',
        );
      }(),
  ],
  types: const [
    SeatType(gubun: 1, name: '이용가능', seatColor: '#4CAF50', baseColor: '#E8F5E9'),
    SeatType(gubun: 9, name: '이용불가', seatColor: '#9E9E9E', baseColor: '#EEEEEE'),
    SeatType(gubun: 10, name: '이용중', seatColor: '#F44336', baseColor: '#FFEBEE'),
  ],
);

/// 두 줄씩 붙은 책상과 통로가 있는 배치. 이용 여부는 좌석 번호로 정해 늘 같다.
RoomSeats demoRoomSeats(int roomNo) {
  final r = _rooms.firstWhere((r) => r.$1 == roomNo, orElse: () => _rooms.first);
  final cols = r.$4, rows = r.$5;
  final now = DateTime.now();
  final seats = <Seat>[];
  var n = 0;
  for (var y = 1; y <= rows; y++) {
    if (y % 3 == 0) continue; // 통로
    for (var x = 1; x <= cols; x++) {
      if (x == cols ~/ 2 + 1) continue; // 가운데 통로
      n++;
      final h = (n * 37 + roomNo * 11) % 10;
      final inUse = h < 4;
      seats.add(
        Seat(
          roomNo: roomNo,
          number: n,
          x: x,
          y: y,
          name: '$n',
          seatType: h == 9 ? 9 : 1,
          useType: inUse && h != 9 ? 1 : 0,
          returnMillis: inUse
              ? now.add(Duration(minutes: 30 + h * 25)).millisecondsSinceEpoch
              : 0,
        ),
      );
    }
  }
  return RoomSeats(roomNo: roomNo, seats: seats);
}
