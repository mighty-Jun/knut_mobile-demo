/// 도서관 모델 — 자료검색 · 대출조회.
///
/// 좌석(NICOM)과 달리 여기는 **JSON API 가 없다.** 페이지 HTML 을 파싱한다
///. 그래서 표가 바뀌면 조용히 깨질 수 있고,
/// 파싱 실패는 빈 화면이 아니라 오류로 드러나야 한다.
library;

import 'dart:convert';
import 'dart:typed_data';

/// 검색 결과 한 건. `Search.Result.ax` 목록의 `dl.bookList` 하나.
class SearchHit {
  const SearchHit({
    required this.cid,
    required this.title,
    required this.detail,
    required this.materialType,
    required this.branch,
    required this.callNo,
    required this.status,
  });

  factory SearchHit.fromJson(Map<String, dynamic> j) => SearchHit(
    cid: '${j['cid'] ?? ''}',
    title: '${j['title'] ?? ''}',
    detail: '${j['detail'] ?? ''}',
    materialType: '${j['type'] ?? ''}',
    branch: '${j['branch'] ?? ''}',
    callNo: '${j['call'] ?? ''}',
    status: '${j['status'] ?? ''}',
  );

  /// 자료 식별자. 상세·소장정보 조회에 쓴다.
  final String cid;
  final String title;

  /// 목록에서 제목 뒤에 붙는 한 줄 — 저자 · 출판사 · 연도.
  /// 원본이 하나의 텍스트 노드로 주기 때문에 쪼개지 않고 그대로 보여 준다.
  final String detail;

  /// 동양서단행본 · 국내 E-book 같은 자료 구분. 목록의 아이콘 `alt` 에서 온다.
  final String materialType;

  /// 소장 도서관 (중앙도서관 등). 없을 수 있다(전자자료 등).
  final String branch;

  /// 청구기호. 목록에서는 `[005.13 L975p]` 처럼 대괄호 안에 온다.
  /// 전자자료처럼 실물이 없으면 빈 값이다.
  final String callNo;

  /// `대출가능` · `대출중` · `소장중` 등. 없을 수 있다.
  final String status;

  /// 지금 빌릴 수 있는가.
  ///
  /// ⚠ `contains('대출')` 로 판정하면 안 된다 — **`대출가능`과 `대출중`이 둘 다
  /// 걸린다.** 전자자료는 `소장중`으로 온다(실물이 없어 대출 개념이 없다).
  bool get available =>
      status.contains('가능') || status.contains('소장중');

  Map<String, dynamic> toJson() => {
    'cid': cid,
    'title': title,
    'detail': detail,
    'type': materialType,
    'branch': branch,
    'call': callNo,
    'status': status,
  };
}

/// 검색 결과 한 페이지.
class SearchPage {
  const SearchPage({
    required this.query,
    required this.page,
    required this.totalCount,
    required this.hits,
  });

  factory SearchPage.fromJson(Map<String, dynamic> j) => SearchPage(
    query: '${j['query'] ?? ''}',
    page: (j['page'] as num?)?.toInt() ?? 1,
    totalCount: (j['total'] as num?)?.toInt() ?? 0,
    hits: [
      for (final h in (j['hits'] as List? ?? []))
        SearchHit.fromJson((h as Map).cast<String, dynamic>()),
    ],
  );

  final String query;
  final int page;

  /// 원본의 `(645건중 10건 출력)` 에서 앞의 수.
  final int totalCount;
  final List<SearchHit> hits;

  Map<String, dynamic> toJson() => {
    'query': query,
    'page': page,
    'total': totalCount,
    'hits': [for (final h in hits) h.toJson()],
  };
}

/// 소장 사본 한 권. `ItemDetailSimple.axa` 의 한 행.
///
/// 표 머리: 등록번호 · 소장위치 · 청구기호 · 도서상태 · 반납기한 · 기능
class Holding {
  const Holding({
    required this.regNo,
    required this.location,
    required this.callNo,
    required this.status,
    required this.dueDate,
  });

  factory Holding.fromJson(Map<String, dynamic> j) => Holding(
    regNo: '${j['reg'] ?? ''}',
    location: '${j['loc'] ?? ''}',
    callNo: '${j['call'] ?? ''}',
    status: '${j['status'] ?? ''}',
    dueDate: '${j['due'] ?? ''}',
  );

  final String regNo;
  final String location;

  /// 청구기호 — 서가에서 책을 찾는 번호. 이 화면의 알맹이다.
  final String callNo;

  /// `대출가능` · `대출중` 등.
  final String status;

  /// 대출 중일 때만 값이 있다.
  final String dueDate;

  bool get available => status.contains('가능');

  Map<String, dynamic> toJson() => {
    'reg': regNo,
    'loc': location,
    'call': callNo,
    'status': status,
    'due': dueDate,
  };
}

/// 자료 상세 — 서지사항 + 소장 사본들.
class BookDetail {
  const BookDetail({
    required this.cid,
    required this.fields,
    required this.holdings,
  });

  factory BookDetail.fromJson(Map<String, dynamic> j) => BookDetail(
    cid: '${j['cid'] ?? ''}',
    fields: [
      for (final f in (j['fields'] as List? ?? []))
        (
          label: '${(f as Map)['k'] ?? ''}',
          value: '${f['v'] ?? ''}',
        ),
    ],
    holdings: [
      for (final h in (j['holdings'] as List? ?? []))
        Holding.fromJson((h as Map).cast<String, dynamic>()),
    ],
  );

  final String cid;

  /// 서지사항. `자료유형`·`서명 / 저자`·`발행사항`·`청구기호` 등 원본 순서 그대로.
  /// 화면마다 필요한 항목이 달라 Map 이 아니라 **순서를 지키는 목록**으로 둔다.
  final List<({String label, String value})> fields;

  final List<Holding> holdings;

  String? field(String label) {
    for (final f in fields) {
      if (f.label == label) return f.value;
    }
    return null;
  }

  String get title => field('서명 / 저자') ?? '';
  String get callNo => field('청구기호') ?? '';

  Map<String, dynamic> toJson() => {
    'cid': cid,
    'fields': [
      for (final f in fields) {'k': f.label, 'v': f.value},
    ],
    'holdings': [for (final h in holdings) h.toJson()],
  };
}

/// 대출 중인 자료 한 건. `mylibrary/Circulation.ax` 의 대출 내역 표.
class Loan {
  const Loan({
    required this.regNo,
    required this.title,
    required this.callNo,
    required this.location,
    required this.loanDate,
    required this.dueDate,
    required this.renewInfo,
    required this.renewable,
    required this.renewNote,
    required this.cid,
    this.branchCode = '',
    this.chargeKey = '',
  });

  factory Loan.fromJson(Map<String, dynamic> j) => Loan(
    regNo: '${j['reg'] ?? ''}',
    title: '${j['title'] ?? ''}',
    callNo: '${j['call'] ?? ''}',
    location: '${j['loc'] ?? ''}',
    loanDate: '${j['from'] ?? ''}',
    dueDate: '${j['due'] ?? ''}',
    renewInfo: '${j['renew'] ?? ''}',
    renewable: j['ok'] == true,
    renewNote: '${j['note'] ?? ''}',
    cid: '${j['cid'] ?? ''}',
    branchCode: '${j['br'] ?? ''}',
    chargeKey: '${j['ck'] ?? ''}',
  );

  final String regNo;
  final String title;

  /// 제목 아래 줄의 `[중앙도서관] 004.56 F727dㅇ2`.
  final String callNo;
  final String location;

  /// `2026/09/01` 형식 원문.
  final String loanDate;
  final String dueDate;

  /// 원본 표의 `연장/연체일` 칸. `1/0` = 연장 1회 / 연체 0일.
  final String renewInfo;

  /// 연장 버튼이 살아 있는지.
  final bool renewable;

  /// 연장이 안 되는 이유 (`연장회수 초과` 등). 원본 버튼의 title 속성.
  final String renewNote;

  /// 자료 상세로 넘어갈 때 쓰는 식별자. 없을 수 있다.
  final String cid;

  /// 연장 버튼 `onclick="renew('01','EM00513296', '1276347')"` 의 1번째 인자.
  /// 연장 불가 항목은 onclick 이 없어 빈 값이다.
  final String branchCode;

  /// 위 onclick 의 3번째 인자(`chargeKey`). `regNo` 가 2번째 인자(`idid`)와 같다.
  final String chargeKey;

  /// 연장에 필요한 정보를 다 가지고 있는지. `renewable` 이 true 여도 파싱이
  /// 실패했으면(원본 구조가 바뀌었으면) false — 화면이 연장을 시도하지 않게 막는다.
  bool get canRenew => renewable && branchCode.isNotEmpty && chargeKey.isNotEmpty;

  /// 반납예정일. 파싱 못 하면 null.
  DateTime? get dueAt => parseSlashDate(dueDate);

  /// 반납까지 남은 날. 오늘이면 0, 지났으면 음수. 모르면 null.
  int? get daysLeft {
    final d = dueAt;
    if (d == null) return null;
    final now = DateTime.now();
    return DateTime(
      d.year,
      d.month,
      d.day,
    ).difference(DateTime(now.year, now.month, now.day)).inDays;
  }

  bool get overdue => (daysLeft ?? 1) < 0;

  Map<String, dynamic> toJson() => {
    'reg': regNo,
    'title': title,
    'call': callNo,
    'loc': location,
    'from': loanDate,
    'due': dueDate,
    'renew': renewInfo,
    'ok': renewable,
    'note': renewNote,
    'cid': cid,
    'br': branchCode,
    'ck': chargeKey,
  };
}

/// 연장 요청 결과. `mylibrary/Renew.json` 응답 `{"result":true,"message":"..."}` 을 그대로 옮긴다.
class RenewResult {
  const RenewResult({required this.success, required this.message});

  final bool success;

  /// 서버가 준 안내문. 성공("2026년 10월 08일까지 연장되었습니다")·실패
  /// ("연장회수를 초과하였습니다" 등) 둘 다 사람이 읽을 문장이라 그대로 보여주면 된다.
  final String message;
}

/// 예약해 둔 자료 한 건.
class LoanReserve {
  const LoanReserve({
    required this.title,
    required this.reservedAt,
    required this.expireAt,
    required this.rank,
  });

  factory LoanReserve.fromJson(Map<String, dynamic> j) => LoanReserve(
    title: '${j['title'] ?? ''}',
    reservedAt: '${j['at'] ?? ''}',
    expireAt: '${j['exp'] ?? ''}',
    rank: '${j['rank'] ?? ''}',
  );

  final String title;
  final String reservedAt;
  final String expireAt;
  final String rank;

  Map<String, dynamic> toJson() => {
    'title': title,
    'at': reservedAt,
    'exp': expireAt,
    'rank': rank,
  };
}

/// 내 대출 현황 한 묶음.
class MyLoans {
  const MyLoans({required this.loans, required this.reserves});

  factory MyLoans.fromJson(Map<String, dynamic> j) => MyLoans(
    loans: [
      for (final l in (j['loans'] as List? ?? []))
        Loan.fromJson((l as Map).cast<String, dynamic>()),
    ],
    reserves: [
      for (final r in (j['reserves'] as List? ?? []))
        LoanReserve.fromJson((r as Map).cast<String, dynamic>()),
    ],
  );

  final List<Loan> loans;
  final List<LoanReserve> reserves;

  bool get isEmpty => loans.isEmpty && reserves.isEmpty;

  /// 반납이 가장 급한 것. 대출이 없으면 null.
  Loan? get mostUrgent {
    Loan? best;
    for (final l in loans) {
      final d = l.daysLeft;
      if (d == null) continue;
      if (best == null || d < best.daysLeft!) best = l;
    }
    return best ?? (loans.isEmpty ? null : loans.first);
  }

  int get overdueCount => loans.where((l) => l.overdue).length;

  /// 지금 더 빌릴 수 있는 권수(한도 − 대출 중). 음수는 0으로 묶는다.
  int remaining({int limit = undergraduateLoanLimit}) =>
      (limit - loans.length).clamp(0, limit);

  Map<String, dynamic> toJson() => {
    'loans': [for (final l in loans) l.toJson()],
    'reserves': [for (final r in reserves) r.toJson()],
  };
}

/// 학부생 대출 정책 — `guide/Static.ax?page=Sub45` 정책 표에서 확인(2026-09-21):
/// 학부생 대출가능책수 5책 · 대출기간 10일 · 연장 1회(홈페이지에서 직접).
/// 페이지 어디에도 "남은 권수"를 서버가 주지 않아 앱이 직접 계산한다.
/// 대학원생·교직원은 10~20책으로 다르지만(같은 표) 이 앱은 학생 전용이라
/// 학부생 값만 쓴다.
const undergraduateLoanLimit = 5;

/// `2026/09/21` → DateTime. 형식이 다르면 null.
DateTime? parseSlashDate(String v) {
  final m = RegExp(r'^(\d{4})/(\d{1,2})/(\d{1,2})$').firstMatch(v.trim());
  if (m == null) return null;
  return DateTime(
    int.parse(m.group(1)!),
    int.parse(m.group(2)!),
    int.parse(m.group(3)!),
  );
}

/// `3일 남음` / `오늘까지` / `2일 지남`.
String fmtDueLabel(int days) {
  if (days == 0) return '오늘까지';
  if (days > 0) return '$days일 남음';
  return '${-days}일 지남';
}

/// 도서관 게시판 글 한 줄. `bbs/Bbs.ax?bbsID=1` 목록의 한 행.
///
/// 행마다 `headers="listNo|listTitle|listWriter|listDate|listSearch|listAppending"`
/// 가 붙어 있어 칸 순서에 기대지 않고 뽑을 수 있다.
class LibraryNotice {
  const LibraryNotice({
    required this.articleId,
    required this.no,
    required this.title,
    required this.writer,
    required this.date,
    required this.views,
    required this.attachCount,
    required this.pinned,
  });

  factory LibraryNotice.fromJson(Map<String, dynamic> j) => LibraryNotice(
    articleId: '${j['id'] ?? ''}',
    no: '${j['no'] ?? ''}',
    title: '${j['title'] ?? ''}',
    writer: '${j['writer'] ?? ''}',
    date: '${j['date'] ?? ''}',
    views: (j['views'] as num?)?.toInt() ?? 0,
    attachCount: (j['att'] as num?)?.toInt() ?? 0,
    pinned: j['pin'] == true,
  );

  final String articleId;

  /// 게시판 번호. 상단 고정글은 숫자가 아니라 `공지` 다.
  final String no;
  final String title;
  final String writer;

  /// `2026-09-07` 원문.
  final String date;
  final int views;
  final int attachCount;

  /// 상단 고정글인지. **고정글은 아래 목록에 같은 글이 또 나온다** — 목록을
  /// 합칠 때 `articleId` 로 걸러야 중복이 안 생긴다.
  final bool pinned;

  Map<String, dynamic> toJson() => {
    'id': articleId,
    'no': no,
    'title': title,
    'writer': writer,
    'date': date,
    'views': views,
    'att': attachCount,
    'pin': pinned,
  };
}

/// 공지 목록 한 페이지.
class NoticePage {
  const NoticePage({
    required this.page,
    required this.lastPage,
    required this.notices,
  });

  factory NoticePage.fromJson(Map<String, dynamic> j) => NoticePage(
    page: (j['page'] as num?)?.toInt() ?? 1,
    lastPage: (j['last'] as num?)?.toInt() ?? 1,
    notices: [
      for (final n in (j['items'] as List? ?? []))
        LibraryNotice.fromJson((n as Map).cast<String, dynamic>()),
    ],
  );

  final int page;
  final int lastPage;
  final List<LibraryNotice> notices;

  Map<String, dynamic> toJson() => {
    'page': page,
    'last': lastPage,
    'items': [for (final n in notices) n.toJson()],
  };
}

/// 공지 본문의 한 덩어리. 글이거나 그림이다.
///
/// 도서관 공지는 **본문이 포스터 이미지 한 장뿐인 경우가 흔하다**(본문 글자수가
/// 100자 남짓). 그래서 글만 뽑으면 화면이 거의 빈다 — 그림을 반드시 살려야 한다.
sealed class NoticeBlock {
  const NoticeBlock();

  Map<String, dynamic> toJson();

  static NoticeBlock fromJson(Map<String, dynamic> j) => j['t'] == 'img'
      ? NoticeImage('${j['v'] ?? ''}')
      : NoticeText('${j['v'] ?? ''}');
}

class NoticeText extends NoticeBlock {
  const NoticeText(this.text);
  final String text;
  @override
  Map<String, dynamic> toJson() => {'t': 'txt', 'v': text};
}

class NoticeImage extends NoticeBlock {
  const NoticeImage(this.url);

  /// 서버 주소이거나 **본문에 박힌 `data:` URI** 다.
  /// 표를 그림으로 만들어 base64 로 붙여 넣은 공지가 실제로 있다.
  final String url;

  bool get isDataUri => url.startsWith('data:');

  /// `data:` URI 면 실제 바이트. 아니면(또는 못 읽으면) null.
  Uint8List? get dataBytes {
    if (!isDataUri) return null;
    final comma = url.indexOf(',');
    if (comma < 0) return null;
    // base64 가 아닌 data: URI 는 다루지 않는다(도서관 공지에서 본 적 없다).
    if (!url.substring(0, comma).contains(';base64')) return null;
    try {
      return base64Decode(url.substring(comma + 1));
    } catch (_) {
      return null;
    }
  }

  @override
  Map<String, dynamic> toJson() => {'t': 'img', 'v': url};
}

/// 첨부파일 하나.
class NoticeAttachment {
  const NoticeAttachment({
    required this.name,
    required this.url,
    required this.bytes,
  });

  factory NoticeAttachment.fromJson(Map<String, dynamic> j) => NoticeAttachment(
    name: '${j['n'] ?? ''}',
    url: '${j['u'] ?? ''}',
    bytes: (j['b'] as num?)?.toInt() ?? 0,
  );

  final String name;
  final String url;
  final int bytes;

  String get sizeLabel {
    if (bytes <= 0) return '';
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / 1048576).toStringAsFixed(1)} MB';
  }

  Map<String, dynamic> toJson() => {'n': name, 'u': url, 'b': bytes};
}

/// 공지 한 건의 본문.
class NoticeDetail {
  const NoticeDetail({
    required this.articleId,
    required this.title,
    required this.writer,
    required this.date,
    required this.views,
    required this.blocks,
    required this.attachments,
  });

  factory NoticeDetail.fromJson(Map<String, dynamic> j) => NoticeDetail(
    articleId: '${j['id'] ?? ''}',
    title: '${j['title'] ?? ''}',
    writer: '${j['writer'] ?? ''}',
    date: '${j['date'] ?? ''}',
    views: '${j['views'] ?? ''}',
    blocks: [
      for (final b in (j['blocks'] as List? ?? []))
        NoticeBlock.fromJson((b as Map).cast<String, dynamic>()),
    ],
    attachments: [
      for (final a in (j['att'] as List? ?? []))
        NoticeAttachment.fromJson((a as Map).cast<String, dynamic>()),
    ],
  );

  final String articleId;
  final String title;
  final String writer;

  /// 상세는 목록과 달리 `2026/08/18 15:08:10` 형식이다.
  final String date;
  final String views;
  final List<NoticeBlock> blocks;
  final List<NoticeAttachment> attachments;

  Map<String, dynamic> toJson() => {
    'id': articleId,
    'title': title,
    'writer': writer,
    'date': date,
    'views': views,
    'blocks': [for (final b in blocks) b.toJson()],
    'att': [for (final a in attachments) a.toJson()],
  };
}

/// 검색 결과 좁히기 선택지 하나. `Search.Result.Facet.axa` 의 `dd.filter`.
class FacetOption {
  const FacetOption({
    required this.label,
    required this.filter,
    required this.count,
  });

  factory FacetOption.fromJson(Map<String, dynamic> j) => FacetOption(
    label: '${j['l'] ?? ''}',
    filter: '${j['f'] ?? ''}',
    count: (j['c'] as num?)?.toInt() ?? 0,
  );

  final String label;

  /// 검색 요청의 `f` 파라미터에 그대로 넣는 조각.
  /// 예) `BR:"01"` · `CLASSID:(1 OR 2 OR 7 OR 8 OR 11)`
  ///
  /// **묶음 구성은 서버가 정한다.** `단행본 = 1·2·7·8·11` 같은 묶음을 앱이
  /// 외워 두면 학교가 자료유형을 늘렸을 때 조용히 어긋난다.
  final String filter;

  final int count;

  Map<String, dynamic> toJson() => {'l': label, 'f': filter, 'c': count};
}

/// 검색 결과를 좁힐 수 있는 것들. 지금은 둘만 쓴다.
class SearchFacets {
  const SearchFacets({required this.branches, required this.types});

  factory SearchFacets.fromJson(Map<String, dynamic> j) => SearchFacets(
    branches: [
      for (final o in (j['br'] as List? ?? []))
        FacetOption.fromJson((o as Map).cast<String, dynamic>()),
    ],
    types: [
      for (final o in (j['cl'] as List? ?? []))
        FacetOption.fromJson((o as Map).cast<String, dynamic>()),
    ],
  );

  /// 소장기관 (`dl#BR`) — 중앙 · 증평 · 의왕.
  final List<FacetOption> branches;

  /// 컨텐츠 유형 (`dl#CLASSID`) — 단행본 · 학위논문 · E-Book 등.
  final List<FacetOption> types;

  bool get isEmpty => branches.isEmpty && types.isEmpty;

  Map<String, dynamic> toJson() => {
    'br': [for (final o in branches) o.toJson()],
    'cl': [for (final o in types) o.toJson()],
  };
}

/// 고른 필터들을 검색의 `f` 파라미터 한 줄로 만든다.
///
/// 원본도 조각을 ` AND ` 로 잇는다(`pyxis.js` 의 `searchFilter`).
String buildFilter(Iterable<FacetOption?> picked) => picked
    .whereType<FacetOption>()
    .map((o) => o.filter)
    .where((f) => f.isNotEmpty)
    .join(' AND ');
