import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/resource.dart';
import '../../data/library/library_models.dart';
import '../../data/library/library_repository.dart';

/// 공지 한 건.
///
/// 본문은 글과 그림이 섞여 있다 — 도서관 공지는 **포스터 한 장이 전부**인 경우가
/// 흔해서 그림을 반드시 그려야 한다(글만 뽑으면 화면이 빈다).
class NoticeDetailPage extends ConsumerWidget {
  const NoticeDetailPage({super.key, required this.articleId});

  final String articleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final res =
        ref.watch(noticeDetailProvider(articleId)).valueOrNull ??
        const ResourceLoading<NoticeDetail>();

    return Scaffold(
      appBar: AppBar(title: const Text('공지')),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(noticeDetailProvider(articleId)),
        child: res.map(
          loading: (v) => v == null
              ? const Center(child: CircularProgressIndicator())
              : _Body(detail: v),
          data: (v, _, _, _) => _Body(detail: v),
          error: (e, v, _) => v != null
              ? _Body(detail: v)
              : ListView(
                  padding: const EdgeInsets.fromLTRB(32, 80, 32, 32),
                  children: [
                    Text('$e', textAlign: TextAlign.center),
                  ],
                ),
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.detail});
  final NoticeDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        Text(detail.title, style: theme.textTheme.titleLarge),
        const SizedBox(height: 6),
        Text(
          [
            if (detail.writer.isNotEmpty) detail.writer,
            if (detail.date.isNotEmpty) detail.date,
            if (detail.views.isNotEmpty) '조회 ${detail.views}',
          ].join(' · '),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const Divider(height: 28),
        if (detail.blocks.isEmpty)
          Text(
            '내용이 없습니다.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          )
        else
          for (final b in detail.blocks) _Block(block: b),
        if (detail.attachments.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text('첨부파일', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final a in detail.attachments) _Attachment(file: a),
        ],
      ],
    );
  }
}

class _Block extends StatelessWidget {
  const _Block({required this.block});
  final NoticeBlock block;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return switch (block) {
      NoticeText(:final text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: SelectableText(
          text,
          style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
        ),
      ),
      NoticeImage(:final url) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: GestureDetector(
          // 공지 그림은 포스터라 글씨가 작다. 눌러서 크게 볼 수 있어야 한다.
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => ImageViewerPage(image: block as NoticeImage),
            ),
          ),
          child: Hero(
            tag: 'notice-img-${url.hashCode}',
            child: ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: _image(theme),
            ),
          ),
        ),
      ),
    };
  }

  /// 그림은 두 갈래다 — 서버 파일(`/Image.file?id=`)과 **본문에 박힌 `data:` URI**.
  /// `Image.network` 는 `data:` 를 못 읽으므로 갈라서 그려야 한다.
  /// (표를 그림으로 만들어 base64 로 붙여 넣은 공지에서 실제로 깨졌다.)
  Widget _image(ThemeData theme) {
    final img = block as NoticeImage;
    Widget failed(String why) => Container(
      padding: const EdgeInsets.symmetric(vertical: 28),
      alignment: Alignment.center,
      color: theme.colorScheme.surfaceContainerHighest,
      child: Text(why, style: theme.textTheme.bodySmall),
    );

    if (img.isDataUri) {
      final bytes = img.dataBytes;
      if (bytes == null) return failed('이미지를 읽지 못했습니다');
      return Image.memory(
        bytes,
        fit: BoxFit.fitWidth,
        errorBuilder: (context, _, _) => failed('이미지를 읽지 못했습니다'),
      );
    }
    return Image.network(
      img.url,
      fit: BoxFit.fitWidth,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CircularProgressIndicator()),
            ),
      errorBuilder: (context, _, _) => failed('이미지를 불러오지 못했습니다'),
    );
  }
}

/// 첨부파일 한 줄. 누르면 내려받아 바로 연다.
///
/// 도서관 첨부는 `.hwp` 가 많아 여는 앱이 없을 수 있다 — 그때는 조용히 실패하지
/// 말고 이유를 알려 준다.
class _Attachment extends ConsumerStatefulWidget {
  const _Attachment({required this.file});
  final NoticeAttachment file;

  @override
  ConsumerState<_Attachment> createState() => _AttachmentState();
}

class _AttachmentState extends ConsumerState<_Attachment> {
  final bool _busy = false;

  Future<void> _open() async {
    // 데모판의 공지에는 첨부파일이 없다. 혹시 있어도 내려받지 않는다.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('데모판에서는 첨부파일을 내려받지 않습니다 (${widget.file.name})')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = widget.file;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: _busy
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.attach_file),
        title: Text(f.name, style: theme.textTheme.bodyMedium),
        subtitle: f.sizeLabel.isEmpty ? null : Text(f.sizeLabel),
        onTap: _open,
      ),
    );
  }
}


/// 공지 그림 전체화면 보기.
///
/// 포스터 한 장에 일정·연락처가 작은 글씨로 들어 있는 경우가 많아, 목록 안에서는
/// 읽히지 않는다. 확대·이동이 되어야 쓸모가 있다.
class ImageViewerPage extends StatefulWidget {
  const ImageViewerPage({super.key, required this.image});

  final NoticeImage image;

  @override
  State<ImageViewerPage> createState() => _ImageViewerPageState();
}

class _ImageViewerPageState extends State<ImageViewerPage> {
  final _controller = TransformationController();
  Offset _doubleTapAt = Offset.zero;

  static const _zoomedScale = 2.5;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _zoomed => _controller.value.getMaxScaleOnAxis() > 1.01;

  void _onDoubleTap() {
    if (_zoomed) {
      _controller.value = Matrix4.identity();
      return;
    }
    // 누른 자리를 가운데로 끌어오면서 확대한다.
    final d = _doubleTapAt;
    _controller.value = Matrix4.identity()
      ..translateByDouble(
        -d.dx * (_zoomedScale - 1),
        -d.dy * (_zoomedScale - 1),
        0,
        1,
      )
      ..scaleByDouble(_zoomedScale, _zoomedScale, _zoomedScale, 1);
  }

  /// 확대 전에는 아무 데나 눌러 닫는다. 확대한 뒤에는 닫지 않는다 —
  /// 끌어서 보는 중에 손가락이 잠깐 멈추면 창이 닫혀 버리기 때문이다.
  void _onTap() {
    if (_zoomed) return;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final bytes = widget.image.dataBytes;
    final Widget child = widget.image.isDataUri
        ? (bytes == null
              ? const _ViewerFailed()
              : Image.memory(
                  bytes,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const _ViewerFailed(),
                ))
        : Image.network(
            widget.image.url,
            fit: BoxFit.contain,
            loadingBuilder: (context, c, progress) => progress == null
                ? c
                : const Center(child: CircularProgressIndicator()),
            errorBuilder: (_, _, _) => const _ViewerFailed(),
          );

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: '닫기',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: GestureDetector(
        onTap: _onTap,
        onDoubleTapDown: (d) => _doubleTapAt = d.localPosition,
        onDoubleTap: _onDoubleTap,
        // ⚠ [InteractiveViewer] 가 **화면을 꽉 채워야** 한다.
        // 예전엔 `Center(child: InteractiveViewer(child: 이미지))` 였는데,
        // 그러면 뷰어가 이미지 크기로 줄어들어 뷰포트가 그 작은 사각형이 되고,
        // 확대한 부분이 그 사각형 밖으로 나가는 순간 잘려 나갔다.
        // 뷰어를 바깥에 두고 [Center] 를 자식으로 넣으면 뷰포트가 화면 전체가 된다.
        child: InteractiveViewer(
          transformationController: _controller,
          minScale: 1,
          maxScale: 6,
          child: Center(
            child: Hero(
              tag: 'notice-img-${widget.image.url.hashCode}',
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewerFailed extends StatelessWidget {
  const _ViewerFailed();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(32),
    child: Text(
      '이미지를 불러오지 못했습니다',
      style: TextStyle(color: Colors.white70),
      textAlign: TextAlign.center,
    ),
  );
}
