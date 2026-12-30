import 'review_model.dart';

/// Public API allowlist, separate from the account owner's private profile.
class FarmerPublicProfile {
  const FarmerPublicProfile({
    required this.id,
    required this.displayName,
    required this.photoUrl,
    required this.location,
    required this.memberSince,
    required this.ratingSummary,
    required this.activeListingsCount,
    required this.completedOrdersCount,
  });
  final int id;
  final String displayName;
  final String? photoUrl, location;
  final DateTime memberSince;
  final RatingSummary ratingSummary;
  final int activeListingsCount, completedOrdersCount;

  factory FarmerPublicProfile.fromJson(Map<String, dynamic> json) =>
      FarmerPublicProfile(
        id: json['id'] as int,
        displayName: json['display_name'] as String,
        photoUrl: json['profile_photo_url'] as String?,
        location: json['location'] as String?,
        memberSince: DateTime.parse(json['member_since'] as String),
        ratingSummary: RatingSummary.fromJson(json),
        activeListingsCount: json['active_listings_count'] as int,
        completedOrdersCount: json['completed_orders_count'] as int,
      );
}
