import 'package:flutter/foundation.dart';
import '../models/farmer_sales_summary.dart';
import '../services/farmer_sales_service.dart';

/// Route-owned, so one farmer's figures are never cached for the next session.
class FarmerSalesProvider extends ChangeNotifier {
  FarmerSalesProvider({FarmerSalesService? service})
    : _service = service ?? FarmerSalesService();
  final FarmerSalesService _service;
  FarmerSalesSummary? summary;
  Object? error;
  int months = 6;
  bool isLoading = false, _disposed = false;
  int _request = 0;
  Future<void>? _pending;

  Future<void> load({int? months}) {
    if (_disposed) return Future.value();
    final selected = months ?? this.months;
    if (isLoading && selected == this.months) return _pending ?? Future.value();
    this.months = selected;
    final request = ++_request;
    isLoading = true;
    summary = null;
    error = null;
    notifyListeners();
    return _pending = _fetch(selected, request);
  }

  Future<void> _fetch(int selected, int request) async {
    try {
      final result = await _service.fetch(months: selected);
      if (_disposed || request != _request) return;
      summary = result;
    } catch (failure) {
      if (_disposed || request != _request) return;
      error = failure;
    } finally {
      if (!_disposed && request == _request) {
        isLoading = false;
        _pending = null;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    super.dispose();
  }
}
