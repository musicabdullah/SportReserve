/// Jedna stranica liste, kako je vraća backend `PagedResult<T>`.
class PagedResult<T> {
  const PagedResult({
    required this.items,
    required this.totalCount,
    required this.page,
    required this.pageSize,
  });

  factory PagedResult.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic> json) itemFromJson,
  ) => PagedResult(
    items: (json['items'] as List)
        .map((item) => itemFromJson(item as Map<String, dynamic>))
        .toList(),
    totalCount: json['totalCount'] as int,
    page: json['page'] as int,
    pageSize: json['pageSize'] as int,
  );

  final List<T> items;
  final int totalCount;
  final int page;
  final int pageSize;
}
