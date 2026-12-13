import '../models/order_model.dart';
import 'api_service.dart';

class OrderService {
  static const _endpoint = '/orders/';

  Future<List<OrderModel>> getOrders({String? status}) async {
    final suffix = status == null || status.isEmpty ? '' : '?status=$status';
    final response = await ApiService.get('$_endpoint$suffix', auth: true);
    final items = response is List
        ? response
        : response is Map && response['results'] is List
        ? response['results'] as List
        : response is Map && response['data'] is List
        ? response['data'] as List
        : const [];
    return items
        .whereType<Map>()
        .map((item) => OrderModel.fromJson(Map<String, dynamic>.from(item)))
        .toList();
  }

  Future<OrderModel> getOrder(String id) async {
    final response = await ApiService.get('$_endpoint$id/', auth: true);
    return OrderModel.fromJson(_dataMap(response));
  }

  Future<OrderModel> updateStatus({
    required String id,
    required String status,
    String note = '',
  }) async {
    final response = await ApiService.patch('$_endpoint$id/status/', {
      'status': status,
      'note': note,
    }, auth: true);
    return OrderModel.fromJson(_dataMap(response));
  }

  Future<OrderModel> cancelOrder({
    required String id,
    required String reason,
  }) async {
    final response = await ApiService.post('$_endpoint$id/cancel/', {
      'reason': reason,
    }, auth: true);
    return OrderModel.fromJson(_dataMap(response));
  }

  Map<String, dynamic> _dataMap(dynamic response) {
    final data = response is Map && response['data'] is Map
        ? response['data']
        : response;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw Exception('Invalid order response received.');
  }
}
