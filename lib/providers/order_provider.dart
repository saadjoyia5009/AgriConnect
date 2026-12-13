import 'package:flutter/material.dart';

import '../models/order_model.dart';
import '../services/order_service.dart';

class OrderProvider extends ChangeNotifier {
  final OrderService _service = OrderService();
  final List<OrderModel> _orders = [];

  bool isLoading = false;
  bool isActionLoading = false;
  String? errorMessage;

  List<OrderModel> get orders => List.unmodifiable(_orders);

  Future<void> fetchOrders() async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      _orders
        ..clear()
        ..addAll(await _service.getOrders());
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading = false;
      notifyListeners();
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

  Future<bool> updateStatus(
    String id,
    String status, {
    String note = '',
  }) async {
    isActionLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _service.updateStatus(id: id, status: status, note: note);
      await fetchOrders();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }

  Future<bool> cancelOrder(String id, String reason) async {
    isActionLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await _service.cancelOrder(id: id, reason: reason);
      await fetchOrders();
      return true;
    } catch (error) {
      errorMessage = error.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isActionLoading = false;
      notifyListeners();
    }
  }
}
