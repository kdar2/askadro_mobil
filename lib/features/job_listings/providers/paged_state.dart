import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vardiya_app/core/network/paginated.dart';

/// Sayfalı liste durumu: yüklenen öğeler + "daha fazla" bilgisi.
class PagedState<T> {
  const PagedState({
    required this.items,
    required this.page,
    required this.lastPage,
    required this.total,
    this.loadingMore = false,
    this.loadMoreError,
  });

  factory PagedState.from(Paginated<T> p) =>
      PagedState(items: p.items, page: p.currentPage, lastPage: p.lastPage, total: p.total);

  static PagedState<T> empty<T>() => PagedState<T>(items: const [], page: 1, lastPage: 1, total: 0);

  final List<T> items;
  final int page;
  final int lastPage;

  /// Sunucunun bildirdiği toplam kayıt sayısı (`pagination.total`).
  final int total;
  final bool loadingMore;

  /// Son "daha fazla yükle" denemesinin hatası (liste korunur).
  final Object? loadMoreError;

  bool get hasMore => page < lastPage;
  bool get isEmpty => items.isEmpty;

  PagedState<T> copyWith({List<T>? items, bool? loadingMore, Object? loadMoreError, bool clearError = false}) => PagedState<T>(
        items: items ?? this.items,
        page: page,
        lastPage: lastPage,
        total: total,
        loadingMore: loadingMore ?? this.loadingMore,
        loadMoreError: clearError ? null : (loadMoreError ?? this.loadMoreError),
      );
}

/// Sonsuz kaydırmalı listeler için ortak taban.
///
/// Alt sınıf `build()` içinde bağımlılıklarını `ref.watch` ile izler ve
/// [loadFirst] döndürür; [fetchPage] tek bir sayfayı getirir.
abstract class PagedNotifier<T> extends AsyncNotifier<PagedState<T>> {
  Future<Paginated<T>> fetchPage(int page);

  /// Tekrarlanan kayıtları ayıklamak için kimlik.
  Object idOf(T item);

  Future<PagedState<T>> loadFirst() async => PagedState.from(await fetchPage(1));

  Future<void> loadMore() async {
    final cur = state.value;
    if (cur == null || state.isLoading || cur.loadingMore || !cur.hasMore) return;
    state = AsyncData(cur.copyWith(loadingMore: true, clearError: true));
    try {
      final next = await fetchPage(cur.page + 1);
      if (!ref.mounted || !_stillAppending(cur)) return;
      final seen = cur.items.map(idOf).toSet();
      final merged = [...cur.items, ...next.items.where((e) => seen.add(idOf(e)))];
      state = AsyncData(PagedState<T>(
        items: merged,
        page: next.currentPage,
        lastPage: next.lastPage,
        total: next.total,
      ));
    } catch (e) {
      if (!ref.mounted || !_stillAppending(cur)) return;
      state = AsyncData(cur.copyWith(loadingMore: false, loadMoreError: e));
    }
  }

  /// Bu arada liste yenilendiyse (filtre değişti vb.) eski sayfayı ekleme.
  bool _stillAppending(PagedState<T> cur) {
    final now = state.value;
    return !state.isLoading && now != null && now.loadingMore && now.page == cur.page && now.items.length == cur.items.length;
  }
}
