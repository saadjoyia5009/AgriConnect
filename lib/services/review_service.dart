import '../models/review_model.dart';
import 'api_service.dart';

class ReviewService {
  static const _timeout = Duration(seconds: 35);

  Future<ReviewModel?> forOrder(String orderId) async {
    try {
      return _review(
        await ApiService.get(
          '/orders/$orderId/review/',
          auth: true,
        ).timeout(_timeout),
      );
    } on ApiException catch (error) {
      if (error.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<ReviewModel> create(
    String orderId,
    int rating,
    String comment,
  ) async => _review(
    await ApiService.post('/orders/$orderId/review/', {
      'rating': rating,
      'comment': comment,
    }, auth: true).timeout(_timeout),
  );

  Future<ReviewModel> edit(
    ReviewModel review,
    int rating,
    String comment,
  ) async {
    final changes = <String, dynamic>{
      if (rating != review.rating) 'rating': rating,
      if (comment != review.comment) 'comment': comment,
    };
    if (changes.isEmpty) return review;
    return _review(
      await ApiService.patch(
        '/reviews/${review.id}/',
        changes,
        auth: true,
      ).timeout(_timeout),
    );
  }

  Future<ReviewModel> reply(int reviewId, String reply) async => _review(
    await ApiService.post('/reviews/$reviewId/reply/', {
      'farmer_reply': reply,
    }, auth: true).timeout(_timeout),
  );

  Future<ReviewPage> forFarmer(int farmerId, {int page = 1}) async {
    final response = await ApiService.get(
      '/farmers/$farmerId/reviews/?page=$page&page_size=20',
      auth: true,
    ).timeout(_timeout);
    return ReviewPage.fromJson(Map<String, dynamic>.from(response as Map));
  }

  ReviewModel _review(dynamic response) =>
      ReviewModel.fromJson(Map<String, dynamic>.from(response as Map));
}
