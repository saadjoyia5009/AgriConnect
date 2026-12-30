import '../models/farmer_public_profile.dart';
import '../models/marketplace_query.dart';
import 'api_service.dart';

class FarmerPublicService {
  static const _timeout = Duration(seconds: 35);
  Future<FarmerPublicProfile> profile(int userId) async =>
      FarmerPublicProfile.fromJson(
        Map<String, dynamic>.from(
          await ApiService.get(
                '/farmers/$userId/',
                auth: true,
              ).timeout(_timeout)
              as Map,
        ),
      );

  Future<MarketplacePage> crops(int userId, {int page = 1}) async =>
      MarketplacePage.fromJson(
        await ApiService.get(
          '/farmers/$userId/crops/?page=$page&page_size=20',
          auth: true,
        ).timeout(_timeout),
      );
}
