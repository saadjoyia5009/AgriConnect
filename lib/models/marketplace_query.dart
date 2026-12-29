import 'crop_model.dart';

/// Only parameters supported by the marketplace contract are serialized.
class MarketplaceQuery {
  static const filterKeys = {
    'category',
    'city',
    'min_price',
    'max_price',
    'harvest_from',
    'harvest_to',
    'min_rating',
  };
  static const orderings = {'-created_at', '-rating', 'price', '-price'};

  MarketplaceQuery({
    Map<String, String> filters = const {},
    String search = '',
    this.ordering = '-created_at',
  }) : filters = Map.unmodifiable({
         for (final entry in filters.entries)
           if (filterKeys.contains(entry.key) && entry.value.trim().isNotEmpty)
             entry.key: entry.value.trim(),
       }),
       search = search.trim() {
    if (!orderings.contains(ordering)) throw ArgumentError.value(ordering);
  }

  final Map<String, String> filters;
  final String search;
  final String ordering;

  int get filterCount => [
    filters.containsKey('category'),
    filters.containsKey('city'),
    filters.containsKey('min_price') || filters.containsKey('max_price'),
    filters.containsKey('harvest_from') || filters.containsKey('harvest_to'),
    filters.containsKey('min_rating'),
  ].where((active) => active).length;

  MarketplaceQuery copyWith({
    Map<String, String>? filters,
    String? search,
    String? ordering,
  }) => MarketplaceQuery(
    filters: filters ?? this.filters,
    search: search ?? this.search,
    ordering: ordering ?? this.ordering,
  );

  Map<String, String> parameters(int page) => {
    ...filters,
    if (search.isNotEmpty) 'search': search,
    'ordering': ordering,
    'page': '$page',
    'page_size': '20',
  };
}

class MarketplacePage {
  const MarketplacePage(this.crops, this.count, this.hasNext);
  final List<CropModel> crops;
  final int count;
  final bool hasNext;

  factory MarketplacePage.fromJson(dynamic data) {
    if (data is! Map || data['results'] is! List || data['count'] is! int) {
      throw const FormatException('Invalid marketplace response');
    }
    return MarketplacePage(
      (data['results'] as List)
          .map(
            (row) => CropModel.fromJson(Map<String, dynamic>.from(row as Map)),
          )
          .toList(),
      data['count'] as int,
      data['next'] != null,
    );
  }
}
