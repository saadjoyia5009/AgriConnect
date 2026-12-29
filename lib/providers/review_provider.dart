import 'package:flutter/foundation.dart';
import '../models/review_model.dart';
import '../services/review_service.dart';

/// Screen-owned state: nothing survives logout/navigation in a global cache.
class OrderReviewProvider extends ChangeNotifier {
  OrderReviewProvider(this.orderId, {ReviewService? service})
    : _service = service ?? ReviewService();
  final String orderId;
  final ReviewService _service;
  ReviewModel? review;
  Object? error;
  bool isLoading = false, hasLoaded = false, _disposed = false;

  Future<void> load() async {
    if (isLoading || _disposed) return;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final value = await _service.forOrder(orderId);
      if (_disposed) return;
      review = value;
      hasLoaded = true;
    } catch (failure) {
      if (!_disposed) error = failure;
    } finally {
      if (!_disposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  void accept(ReviewModel value) {
    if (_disposed) return;
    review = value;
    hasLoaded = true;
    error = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class FarmerReviewsProvider extends ChangeNotifier {
  FarmerReviewsProvider(this.farmerId, {ReviewService? service})
    : _service = service ?? ReviewService();
  final int farmerId;
  final ReviewService _service;
  final List<ReviewModel> _reviews = [];
  List<ReviewModel> get reviews => List.unmodifiable(_reviews);
  RatingSummary? summary;
  Object? error;
  bool isLoading = false, hasLoaded = false, _disposed = false;
  int? _nextPage;
  bool get hasMore => _nextPage != null;

  Future<void> load({bool more = false}) async {
    if (_disposed || isLoading || (more && !hasMore)) return;
    final page = more ? _nextPage! : 1;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final result = await _service.forFarmer(farmerId, page: page);
      if (_disposed) return;
      if (result.nextPage != null && result.nextPage! <= page) {
        throw const FormatException('Invalid review pagination');
      }
      if (!more) _reviews.clear();
      for (final review in result.reviews) {
        final index = _reviews.indexWhere((item) => item.id == review.id);
        if (index < 0) {
          _reviews.add(review);
        } else {
          _reviews[index] = review;
        }
      }
      summary = result.summary;
      _nextPage = result.nextPage;
      hasLoaded = true;
    } catch (failure) {
      if (!_disposed) error = failure;
    } finally {
      if (!_disposed) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  void accept(ReviewModel value) {
    if (_disposed) return;
    final index = _reviews.indexWhere((item) => item.id == value.id);
    if (index >= 0) {
      if (value.isHidden) {
        _reviews.removeAt(index);
      } else {
        _reviews[index] = value;
      }
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
