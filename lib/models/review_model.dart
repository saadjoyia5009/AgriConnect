class RatingSummary {
  const RatingSummary({this.average, this.count = 0});
  final double? average;
  final int count;

  factory RatingSummary.fromJson(Map<String, dynamic> json) => RatingSummary(
    average: json['avg_rating'] == null
        ? null
        : double.parse(json['avg_rating'].toString()),
    count: (json['rating_count'] as num?)?.toInt() ?? 0,
  );
}

class ReviewModel {
  const ReviewModel({
    required this.id,
    required this.orderId,
    required this.buyerId,
    required this.farmerId,
    required this.rating,
    required this.comment,
    required this.farmerReply,
    required this.isHidden,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id, orderId, buyerId, farmerId, rating;
  final String comment, farmerReply;
  final bool isHidden;
  final DateTime createdAt, updatedAt;

  factory ReviewModel.fromJson(Map<String, dynamic> json) {
    final rating = json['rating'] as int;
    if (rating < 1 || rating > 5) throw const FormatException('Invalid rating');
    return ReviewModel(
      id: json['id'] as int,
      orderId: json['order'] as int,
      buyerId: json['buyer'] as int,
      farmerId: json['farmer'] as int,
      rating: rating,
      comment: json['comment'] as String,
      farmerReply: json['farmer_reply'] as String,
      isHidden: json['is_hidden'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class ReviewPage {
  const ReviewPage({
    required this.reviews,
    required this.summary,
    required this.count,
    required this.nextPage,
  });
  final List<ReviewModel> reviews;
  final RatingSummary summary;
  final int count;
  final int? nextPage;

  factory ReviewPage.fromJson(Map<String, dynamic> json) {
    final next = json['next'];
    final page = next == null
        ? null
        : int.tryParse(Uri.parse(next as String).queryParameters['page'] ?? '');
    if (next != null && (page == null || page < 1)) {
      throw const FormatException('Invalid review pagination');
    }
    return ReviewPage(
      reviews: (json['results'] as List)
          .map(
            (item) =>
                ReviewModel.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
      summary: RatingSummary.fromJson(json),
      count: json['count'] as int,
      nextPage: page,
    );
  }
}
