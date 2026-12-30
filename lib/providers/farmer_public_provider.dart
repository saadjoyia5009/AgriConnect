import 'package:flutter/foundation.dart';
import '../models/crop_model.dart';
import '../models/farmer_public_profile.dart';
import '../services/farmer_public_service.dart';
import 'review_provider.dart';

/// Owned by a single profile route; never cached across users or sessions.
class FarmerPublicProvider extends ChangeNotifier {
  FarmerPublicProvider(this.userId, {FarmerPublicService? service})
    : _service = service ?? FarmerPublicService(),
      reviews = FarmerReviewsProvider(userId) {
    reviews.addListener(_notify);
  }
  final int userId;
  final FarmerPublicService _service;
  final FarmerReviewsProvider reviews;
  FarmerPublicProfile? profile;
  Object? error, cropsError;
  bool isLoading = false,
      cropsLoading = false,
      cropsLoaded = false,
      hasMoreCrops = false;
  bool _disposed = false;
  int _page = 0;
  final List<CropModel> _crops = [];
  List<CropModel> get crops => List.unmodifiable(_crops);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> refresh() async {
    if (_disposed || isLoading || cropsLoading || reviews.isLoading) return;
    isLoading = true;
    error = null;
    profile = null;
    _crops.clear();
    cropsLoaded = false;
    cropsError = null;
    hasMoreCrops = false;
    _page = 0;
    _notify();
    try {
      final value = await _service.profile(userId);
      if (_disposed) return;
      if (value.id != userId) throw const FormatException('Unexpected farmer');
      profile = value;
    } catch (failure) {
      if (!_disposed) error = failure;
    } finally {
      if (!_disposed) {
        isLoading = false;
        _notify();
      }
    }
    // A hidden/inactive/nonexistent profile must not reveal its reviews via
    // the older reviews endpoint, whose eligibility rules differ.
    if (_disposed || profile == null) return;
    await Future.wait([loadCrops(), reviews.load()]);
  }

  Future<void> loadCrops({bool more = false}) async {
    if (_disposed ||
        profile == null ||
        isLoading ||
        cropsLoading ||
        (more && !hasMoreCrops)) {
      return;
    }
    cropsLoading = true;
    cropsError = null;
    _notify();
    final page = more ? _page + 1 : 1;
    try {
      final result = await _service.crops(userId, page: page);
      if (_disposed) return;
      if (!more) _crops.clear();
      final ids = _crops.map((crop) => crop.id).toSet();
      _crops.addAll(result.crops.where((crop) => ids.add(crop.id)));
      _page = page;
      cropsLoaded = true;
      hasMoreCrops = result.hasNext;
    } catch (failure) {
      if (!_disposed) cropsError = failure;
    } finally {
      if (!_disposed) {
        cropsLoading = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    reviews.removeListener(_notify);
    reviews.dispose();
    super.dispose();
  }
}
