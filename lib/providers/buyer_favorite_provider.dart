import 'package:flutter/foundation.dart';

import '../models/crop_model.dart';
import '../services/api_service.dart';
import '../services/buyer_favorite_service.dart';
import 'auth_provider.dart';

class BuyerFavoriteProvider extends ChangeNotifier {
  BuyerFavoriteProvider({AuthProvider? auth}) : _auth = auth {
    _buyerId = _currentBuyer;
    _auth?.addListener(_sessionChanged);
  }

  final AuthProvider? _auth;
  int? _buyerId;
  int _generation = 0;
  Future<void>? _loading;
  bool isLoading = false;
  bool isSubmitting = false;
  bool hasLoaded = false;
  String? errorMessage;
  String? loadError;
  String _selectedCategory = 'All Favorites';
  final List<CropModel> _favorites = [];

  int? get _currentBuyer => _auth?.role == 'buyer' ? _auth?.userId : null;
  bool get _allowed => _auth == null || _buyerId != null;
  bool get isBusy => isLoading || isSubmitting;
  String get selectedCategory => _selectedCategory;
  List<CropModel> get allFavorites => List.unmodifiable(_favorites);
  List<CropModel> get favoriteCrops => _selectedCategory == 'All Favorites'
      ? allFavorites
      : _favorites
            .where(
              (crop) =>
                  crop.category.toLowerCase() ==
                  _selectedCategory.toLowerCase(),
            )
            .toList();

  bool isFavorite(String cropId) => _favorites.any((crop) => crop.id == cropId);
  bool canToggle(CropModel crop) =>
      _allowed && !isBusy && (isFavorite(crop.id) || crop.status == 'active');

  void _sessionChanged() {
    if (_buyerId == _currentBuyer) return;
    _buyerId = _currentBuyer;
    _generation++;
    _favorites.clear();
    _loading = null;
    isLoading = isSubmitting = hasLoaded = false;
    errorMessage = loadError = null;
    _selectedCategory = 'All Favorites';
    notifyListeners();
  }

  Future<void> fetchFavorites() {
    if (!_allowed || isSubmitting) return Future.value();
    if (_loading != null) return _loading!;
    final generation = _generation;
    isLoading = true;
    errorMessage = loadError = null;
    notifyListeners();
    return _loading = _fetch(generation);
  }

  Future<void> _fetch(int generation) async {
    try {
      final crops = await BuyerFavoriteService.fetchFavorites();
      if (generation != _generation) return;
      _favorites
        ..clear()
        ..addAll(crops);
      hasLoaded = true;
    } catch (_) {
      if (generation != _generation) return;
      loadError = 'Unable to load favourites. Please try again.';
      errorMessage = loadError;
    } finally {
      if (generation == _generation) {
        isLoading = false;
        _loading = null;
        notifyListeners();
      }
    }
  }

  Future<bool> toggleFavorite(CropModel crop) async {
    if (!canToggle(crop)) return false;
    final generation = _generation;
    if (!hasLoaded || loadError != null) await fetchFavorites();
    if (generation != _generation || !hasLoaded || loadError != null) {
      return false;
    }
    return _change(crop.id, remove: isFavorite(crop.id));
  }

  Future<bool> removeFavorite(String id) => _change(id, remove: true);

  Future<bool> _change(String id, {required bool remove}) async {
    if (!_allowed || isBusy) return false;
    final generation = _generation;
    isSubmitting = true;
    errorMessage = null;
    notifyListeners();
    try {
      if (remove) {
        await BuyerFavoriteService.removeFavorite(id);
        if (generation != _generation) return false;
        _favorites.removeWhere((crop) => crop.id == id);
      } else {
        final crop = await BuyerFavoriteService.addFavorite(id);
        if (generation != _generation) return false;
        _favorites.removeWhere((item) => item.id == id);
        _favorites.insert(0, crop);
      }
      return true;
    } catch (error) {
      if (generation != _generation) return false;
      errorMessage = error is ApiException && error.statusCode == 404 && !remove
          ? 'This crop is no longer available to add to favourites.'
          : 'Unable to update favourites. Please try again.';
      return false;
    } finally {
      if (generation == _generation) {
        isSubmitting = false;
        notifyListeners();
      }
    }
  }

  void changeCategory(String category) {
    _selectedCategory = category;
    notifyListeners();
  }

  void clearError() {
    errorMessage = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    _auth?.removeListener(_sessionChanged);
    super.dispose();
  }
}
