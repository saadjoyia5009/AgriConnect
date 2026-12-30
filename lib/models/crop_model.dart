import 'review_model.dart';
import 'crop_photo.dart';

class CropModel {
  final String id;
  final double? avgRating;
  final int ratingCount;

  RatingSummary get ratingSummary =>
      RatingSummary(average: avgRating, count: ratingCount);

  final String farmerId;
  final String farmerName;

  final String name;
  final String imageUrl;
  final List<CropPhoto> images;

  /// Legacy responses may contain only the cover. Cards still use imageUrl.
  List<CropPhoto> get displayImages => images.isNotEmpty
      ? images
      : imageUrl.isEmpty
      ? const []
      : [CropPhoto(id: null, url: imageUrl, isCover: true)];
  final String quantity;
  final String price;
  final String unit;
  final String category;
  final String status;
  final bool isOrganic;
  final bool isReadyToShip;
  final String location;
  final String description;
  final String harvestDate;
  final bool isPremiumGrade;

  CropModel({
    required this.id,
    this.avgRating,
    this.ratingCount = 0,
    this.farmerId = '',
    this.farmerName = '',
    required this.name,
    required this.imageUrl,
    this.images = const [],
    required this.quantity,
    required this.price,
    required this.unit,
    required this.category,
    required this.status,
    required this.isOrganic,
    required this.isReadyToShip,
    required this.location,
    required this.description,
    required this.harvestDate,
    this.isPremiumGrade = false,
  });

  factory CropModel.fromJson(Map<String, dynamic> json) {
    final summary = RatingSummary.fromJson(json);
    return CropModel(
      avgRating: summary.average,
      ratingCount: summary.count,
      id: json["id"]?.toString() ?? "",
      images: json['images'] is List
          ? List<CropPhoto>.unmodifiable(
              (json['images'] as List).whereType<Map>().map(
                (item) => CropPhoto.fromJson(Map<String, dynamic>.from(item)),
              ),
            )
          : const [],

      farmerId:
          json["farmer_id"]?.toString() ??
          json["farmerId"]?.toString() ??
          json["farmer"]?.toString() ??
          "",

      farmerName:
          json["farmer_name"]?.toString() ??
          json["farmerName"]?.toString() ??
          "",

      name: json["name"]?.toString() ?? "",

      imageUrl:
          json["image"]?.toString() ??
          json["image_url"]?.toString() ??
          json["imageUrl"]?.toString() ??
          "",

      quantity: json["quantity"]?.toString() ?? "",

      price:
          json["price_per_unit"]?.toString() ?? json["price"]?.toString() ?? "",

      unit: json["unit"]?.toString() ?? "",

      category: json["category"]?.toString() ?? "",

      status: json["status"]?.toString() ?? "active",

      isOrganic: json["is_organic"] ?? json["isOrganic"] ?? false,

      isReadyToShip:
          json["is_delivery_available"] ??
          json["is_ready_to_ship"] ??
          json["isReadyToShip"] ??
          false,

      location:
          json["farm_location"]?.toString() ??
          json["location"]?.toString() ??
          "",

      description: json["description"]?.toString() ?? "",

      harvestDate:
          json["estimated_harvest_date"]?.toString() ??
          json["harvest_date"]?.toString() ??
          json["harvestDate"]?.toString() ??
          "",

      isPremiumGrade:
          json["is_premium_grade"] ?? json["isPremiumGrade"] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      "id": id,
      "farmer_id": farmerId,
      "farmer_name": farmerName,
      "name": name,
      "image": imageUrl,
      "image_url": imageUrl,
      "images": images.map((image) => image.toJson()).toList(),
      "quantity": quantity,
      "price": price,
      "unit": unit,
      "category": category,
      "status": status,
      "is_organic": isOrganic,
      "is_ready_to_ship": isReadyToShip,
      "location": location,
      "description": description,
      "harvest_date": harvestDate,
      "is_premium_grade": isPremiumGrade,
    };
  }

  CropModel copyWith({
    String? id,
    String? farmerId,
    String? farmerName,
    String? name,
    String? imageUrl,
    List<CropPhoto>? images,
    String? quantity,
    String? price,
    String? unit,
    String? category,
    String? status,
    bool? isOrganic,
    bool? isReadyToShip,
    String? location,
    String? description,
    String? harvestDate,
    bool? isPremiumGrade,
  }) {
    return CropModel(
      id: id ?? this.id,
      avgRating: avgRating,
      ratingCount: ratingCount,
      farmerId: farmerId ?? this.farmerId,
      farmerName: farmerName ?? this.farmerName,
      name: name ?? this.name,
      imageUrl: imageUrl ?? this.imageUrl,
      images: images ?? this.images,
      quantity: quantity ?? this.quantity,
      price: price ?? this.price,
      unit: unit ?? this.unit,
      category: category ?? this.category,
      status: status ?? this.status,
      isOrganic: isOrganic ?? this.isOrganic,
      isReadyToShip: isReadyToShip ?? this.isReadyToShip,
      location: location ?? this.location,
      description: description ?? this.description,
      harvestDate: harvestDate ?? this.harvestDate,
      isPremiumGrade: isPremiumGrade ?? this.isPremiumGrade,
    );
  }
}
