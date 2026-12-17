/// stale-while-revalidate 를 UI 로 전달하기 위한 래퍼.
///
/// - [Resource.loading] : 첫 로드 중 (캐시가 있으면 [value] 동봉)
/// - [Resource.data]    : 값 있음. [isStale] = 갱신이 필요/진행 중
/// - [Resource.error]   : 갱신 실패. 캐시가 있으면 [value] 동봉 → 계속 표시
sealed class Resource<T> {
  const Resource(this.value, this.updatedAt);

  final T? value;
  final DateTime? updatedAt;

  bool get hasValue => value != null;

  R map<R>({
    required R Function(T? value) loading,
    required R Function(
      T value,
      DateTime? updatedAt,
      bool isStale,
      bool changed,
    )
    data,
    required R Function(Object error, T? value, DateTime? updatedAt) error,
  }) {
    final self = this;
    return switch (self) {
      ResourceLoading<T>() => loading(self.value),
      ResourceData<T>() => data(
        self.value,
        self.updatedAt,
        self.isStale,
        self.changed,
      ),
      ResourceError<T>() => error(self.error, self.value, self.updatedAt),
    };
  }
}

class ResourceLoading<T> extends Resource<T> {
  const ResourceLoading([super.value, super.updatedAt]);
}

class ResourceData<T> extends Resource<T> {
  const ResourceData(
    T super.value,
    super.updatedAt, {
    this.isStale = false,
    this.changed = false,
  });

  /// 갱신이 필요/진행 중.
  final bool isStale;

  /// 이번 갱신에서 원격 데이터가 캐시와 달라 실제로 교체됨.
  final bool changed;

  @override
  T get value => super.value as T;
}

class ResourceError<T> extends Resource<T> {
  const ResourceError(this.error, [super.value, super.updatedAt]);
  final Object error;
}
