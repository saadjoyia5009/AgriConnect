import '../models/order_model.dart';
import 'api_service.dart';

class OrderService {
  static const _endpoint = '/orders/';

  Future<List<OrderModel>> getOrders({String? status}) async {
    final suffix = status == null || status.isEmpty ? '' : '?status=$status';
    final response = await ApiService.get(
      '$_endpoint$suffix',
      auth: true,
    ).timeout(const Duration(seconds: 35));
    final items = response is List
        ? response
        : response is Map && response['results'] is List
        ? response['results'] as List
        : response is Map && response['data'] is List
        ? response['data'] as List
        : throw Exception('Invalid order list received.');
    return items.map<OrderModel>((item) {
      if (item is! Map || item['id'] == null) {
        throw Exception('Invalid order received.');
      }
      return _readOrder(item, item['id'].toString());
    }).toList();
  }

  Future<OrderModel> getOrder(String id) async {
    final response = await ApiService.get(
      '$_endpoint$id/',
      auth: true,
    ).timeout(const Duration(seconds: 35));
    return _readOrder(response, id);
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
    return _readOrder(response, id, expectedStatus: status);
  }

  Future<OrderModel> cancelOrder({
    required String id,
    required String reason,
  }) async {
    final response = await ApiService.post('$_endpoint$id/cancel/', {
      'reason': reason,
    }, auth: true);
    return _readOrder(response, id, expectedStatus: 'cancelled');
  }

  OrderModel _readOrder(dynamic response, String id, {String? expectedStatus}) {
    final order = OrderModel.fromJson(_dataMap(response));
    if (order.id != id ||
        order.status.isEmpty ||
        (expectedStatus != null && order.status != expectedStatus) ||
        (expectedStatus == 'completed' &&
            (order.inquiryId.isEmpty || order.inquiryStatus != 'completed'))) {
      throw Exception('Invalid order response received.');
    }
    return order;
  }

  Map<String, dynamic> _dataMap(dynamic response) {
    final data = response is Map && response['data'] is Map
        ? response['data']
        : response;
    if (data is Map) return Map<String, dynamic>.from(data);
    throw Exception('Invalid order response received.');
  }
}
