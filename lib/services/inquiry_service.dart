import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/utils/crop_amount.dart';

class InquiryService {
  static const String _endpoint = "/inquiries/";

  static Future<List<dynamic>> fetchInquiries() async {
    final response = await ApiService.get(_endpoint, auth: true);

    final items = response is Map
        ? response['results'] ?? response['data']
        : response;
    if (items is! List ||
        items.any(
          (item) =>
              item is! Map ||
              item['id'] == null ||
              !const {
                'pending',
                'accepted',
                'rejected',
                'completed',
              }.contains(item['status']),
        )) {
      throw Exception('Invalid inquiry list received.');
    }
    return items;
  }

  static Future<Map<String, dynamic>> sendInquiry({
    required String cropId,
    required String quantity,
    required String offeredPrice,
    required String deliveryDate,
    required String message,
  }) async {
    if ((parseCropAmount(quantity) ?? 0) <= 0) {
      throw Exception(
        'Enter a positive quantity with up to two decimal places.',
      );
    }
    if ((parseCropAmount(offeredPrice) ?? 0) <= 0) {
      throw Exception(
        'Enter a positive offered price with up to two decimal places.',
      );
    }
    final response = await ApiService.post(_endpoint, {
      "crop": cropId,
      "quantity_requested": quantity.trim(),
      "offered_price": offeredPrice.trim(),
      "delivery_date": deliveryDate,
      "message": message,
    }, auth: true);

    if (response is Map<String, dynamic>) {
      return response;
    }

    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }

    throw Exception("Invalid inquiry response received.");
  }

  static Future<Map<String, dynamic>> acceptInquiry(String id) async {
    final response = await ApiService.patch(
      "$_endpoint$id/accept/",
      {},
      auth: true,
    );

    if (response is Map<String, dynamic>) {
      return response;
    }

    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }

    throw Exception("Invalid accept inquiry response.");
  }

  static Future<Map<String, dynamic>> rejectInquiry(String id) async {
    final response = await ApiService.patch(
      "$_endpoint$id/reject/",
      {},
      auth: true,
    );

    if (response is Map<String, dynamic>) {
      return response;
    }

    if (response is Map) {
      return Map<String, dynamic>.from(response);
    }

    throw Exception("Invalid reject inquiry response.");
  }
}
