import 'json.dart';

/// Sayfalı liste. Backend sayfalama bilgisini `pagination`, `meta` veya kökte
/// döndürebilir; hepsi desteklenir.
class Paginated<T> {
  const Paginated({
    required this.items,
    required this.currentPage,
    required this.lastPage,
    required this.total,
  });

  final List<T> items;
  final int currentPage;
  final int lastPage;
  final int total;

  bool get hasMore => currentPage < lastPage;

  static Paginated<T> fromResponse<T>(
    Object? body,
    T Function(Json) itemFromJson, {
    List<String> listKeys = const ['items', 'requests', 'jobs', 'notifications', 'applications', 'payments'],
  }) {
    final root = asMap(body);
    final data = root['data'];
    final list = unwrapList(body, keys: listKeys);
    final meta = asMap(root['pagination'] ?? root['meta'] ?? (data is Map ? (data['pagination'] ?? data['meta']) : null));
    // Laravel paginator bazen `data` içinde gelir: {data: {current_page, data: [...], last_page}}
    final source = meta.isNotEmpty
        ? meta
        : (data is Map && data.containsKey('current_page') ? asMap(data) : root);
    final items = asMapList(list).map(itemFromJson).toList();
    final current = asInt(source['current_page'], 1);
    final last = asInt(source['last_page'], current);
    return Paginated<T>(
      items: items,
      currentPage: current,
      lastPage: last,
      total: asInt(source['total'], items.length),
    );
  }

  Paginated<T> appendPage(Paginated<T> next) => Paginated<T>(
        items: [...items, ...next.items],
        currentPage: next.currentPage,
        lastPage: next.lastPage,
        total: next.total,
      );
}
