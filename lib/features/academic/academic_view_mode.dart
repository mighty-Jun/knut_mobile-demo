import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/cache/cache_providers.dart';

enum AcademicViewMode { tile, list }

const _key = 'ui/academic_view';

/// 학사 탭 보기 방식. 앱을 다시 켜도 유지되도록 로컬 캐시에 남긴다.
class AcademicViewModeNotifier extends Notifier<AcademicViewMode> {
  @override
  AcademicViewMode build() {
    _restore();
    return AcademicViewMode.tile;
  }

  Future<void> _restore() async {
    final e = await ref.read(appDbProvider).getEntry(_key);
    if (e?.payload == 'list') state = AcademicViewMode.list;
  }

  void toggle() {
    state = state == AcademicViewMode.tile
        ? AcademicViewMode.list
        : AcademicViewMode.tile;
    ref.read(appDbProvider).putEntry(_key, state.name, '');
  }
}

final academicViewModeProvider =
    NotifierProvider<AcademicViewModeNotifier, AcademicViewMode>(
      AcademicViewModeNotifier.new,
    );
