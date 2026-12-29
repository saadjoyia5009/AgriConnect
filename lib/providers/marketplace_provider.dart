import 'dart:async';
import 'package:flutter/foundation.dart';
import '../models/crop_model.dart';
import '../models/marketplace_query.dart';
import '../services/crop_service.dart';

/// Route-owned state: dashboard previews cannot overwrite browse requests.
class MarketplaceProvider extends ChangeNotifier {
  MarketplaceProvider({MarketplaceQuery? query})
    : query = query ?? MarketplaceQuery();
  MarketplaceQuery query;
  List<CropModel> _crops = [];
  List<CropModel> get crops => List.unmodifiable(_crops);
  int count = 0;
  bool isLoading = false;
  bool isLoadingMore = false;
  bool hasNext = false;
  Object? error;
  Object? moreError;
  int _page = 0;
  int _generation = 0;
  bool _disposed = false;
  Timer? _debounce;

  void search(String value) {
    _debounce?.cancel();
    query = query.copyWith(search: value);
    // Invalidate immediately, including during the debounce interval.
    _generation++;
    _clear();
    isLoading = true;
    notifyListeners();
    _debounce = Timer(const Duration(milliseconds: 500), refresh);
  }

  Future<void> apply(MarketplaceQuery value) {
    query = value;
    return refresh();
  }

  Future<void> removeFilter(String key) {
    final filters = Map<String, String>.from(query.filters)..remove(key);
    return apply(query.copyWith(filters: filters));
  }

  Future<void> reset() => apply(MarketplaceQuery());

  void _clear() {
    _crops = [];
    count = 0;
    _page = 0;
    hasNext = false;
    error = null;
    moreError = null;
    isLoadingMore = false;
  }

  Future<void> refresh() async {
    _debounce?.cancel();
    final generation = ++_generation;
    _clear();
    isLoading = true;
    notifyListeners();
    try {
      final result = await CropService.fetchMarketplaceCrops(query: query);
      if (_disposed || generation != _generation) return;
      _crops = result.crops;
      count = result.count;
      hasNext = result.hasNext;
      _page = 1;
    } catch (e) {
      if (_disposed || generation != _generation) return;
      error = e;
    } finally {
      if (!_disposed && generation == _generation) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (isLoading || isLoadingMore || !hasNext || _disposed) return;
    final generation = _generation;
    isLoadingMore = true;
    moreError = null;
    notifyListeners();
    try {
      // Rebuild our own URL; never send credentials to pagination link hosts.
      final result = await CropService.fetchMarketplaceCrops(
        query: query,
        page: _page + 1,
      );
      if (_disposed || generation != _generation) return;
      final ids = _crops.map((crop) => crop.id).toSet();
      _crops.addAll(result.crops.where((crop) => ids.add(crop.id)));
      count = result.count;
      hasNext = result.hasNext;
      _page++;
    } catch (e) {
      if (_disposed || generation != _generation) return;
      moreError = e;
    } finally {
      if (!_disposed && generation == _generation) {
        isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    _debounce?.cancel();
    super.dispose();
  }
}
