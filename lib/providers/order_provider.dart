import 'package:flutter/material.dart';

import '../models/order_model.dart';
import '../services/order_service.dart';

class OrderProvider extends ChangeNotifier {
  OrderProvider({this.onOrderChanged});

  final Future<void> Function(OrderModel)? onOrderChanged;
  final OrderService _service = OrderService();
  final List<OrderModel> _orders = [];
  int _loadVersion = 0;

  bool isLoading = false;
  bool isActionLoading = false;
  String? errorMessage;

  List<OrderModel> get orders => List.unmodifiable(_orders);

  Future<void> fetchOrders() async {
    final version = ++_loadVersion;
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final orders = await _service.getOrders();
      if (version != _loadVersion) return;
      _orders
        ..clear()
        ..addAll(orders);
    } catch (error) {
      if (version != _loadVersion) return;
      errorMessage = error.toString().replaceFirst('Exception: ', '');
    } finally {
      if (version == _loadVersion) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<OrderModel?> fetchOrder(String id) async {
    try {
      return await _service.getOrder(id);
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return null;
    }
  }

  Future<OrderModel?> updateStatus(
    String id,
    String status, {
    String note = '',
  }) {
    return _submit(
      () => _service.updateStatus(id: id, status: status, note: note),
    );
  }

  Future<OrderModel?> cancelOrder(String id, String reason) {
    return _submit(() => _service.cancelOrder(id: id, reason: reason));
  }

  Future<OrderModel?> _submit(Future<OrderModel> Function() submit) async {
    if (isActionLoading) return null;
    isActionLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      final order = await submit();
      final index = _orders.indexWhere((item) => item.id == order.id);
      if (index >= 0) {
        _orders[index] = order;
      } else {
        _orders.insert(0, order);
      }
      // Both list providers retain the confirmed response if a reload fails.
      await Future.wait([
        fetchOrders(),
        if (onOrderChanged != null) onOrderChanged!(order),
      ]);
      return order;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      return null;
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }
}
