class OrderHistoryItem {
  final String status;
  final String note;
  final String createdAt;

  const OrderHistoryItem({
    required this.status,
    required this.note,
    required this.createdAt,
  });

  factory OrderHistoryItem.fromJson(Map<String, dynamic> json) {
    return OrderHistoryItem(
      status: (json['status'] ?? '').toString(),
      note: (json['note'] ?? '').toString(),
      createdAt: (json['created_at'] ?? json['timestamp'] ?? '').toString(),
    );
  }
}

class OrderModel {
  final String id;
  final String cropName;
  final String cropImage;
  final String quantity;
  final String totalPrice;
  final String status;
  final String deliveryDate;
  final String inquiryId;
  final String inquiryStatus;
  final List<OrderHistoryItem> history;

  const OrderModel({
    required this.id,
    required this.cropName,
    required this.cropImage,
    required this.quantity,
    required this.totalPrice,
    required this.status,
    this.deliveryDate = '',
    this.inquiryId = '',
    this.inquiryStatus = '',
    this.history = const [],
  });

  factory OrderModel.fromJson(Map<String, dynamic> json) {
    final crop = json['crop'] is Map<String, dynamic>
        ? json['crop'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final history = json['history'] is List
        ? (json['history'] as List)
              .whereType<Map<String, dynamic>>()
              .map(OrderHistoryItem.fromJson)
              .toList()
        : <OrderHistoryItem>[];

    return OrderModel(
      id: (json['id'] ?? '').toString(),
      cropName: (json['crop_name'] ?? crop['name'] ?? '').toString(),
      cropImage: (json['crop_image'] ?? crop['image'] ?? '').toString(),
      quantity: (json['quantity'] ?? '').toString(),
      totalPrice: (json['total_price'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      deliveryDate: json['delivery_date']?.toString() ?? '',
      inquiryId: json['inquiry_id']?.toString() ?? '',
      inquiryStatus: json['inquiry_status']?.toString() ?? '',
      history: history,
    );
  }
}
