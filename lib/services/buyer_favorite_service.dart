import '../models/crop_model.dart';
import 'api_service.dart';

class BuyerFavoriteService {
  static const _endpoint = '/crops/favourites/';

  static CropModel _crop(Object? value) {
    if (value is! Map || value['crop'] is! Map<String, dynamic>) {
      throw const FormatException('Invalid favourite response.');
    }
    final crop = value['crop'] as Map<String, dynamic>;
    if (crop['id'] is! int ||
        crop['name'] is! String ||
        !const {'active', 'sold_out', 'draft'}.contains(crop['status'])) {
      throw const FormatException('Invalid favourite crop.');
    }
    return CropModel.fromJson(crop);
  }

  static Future<List<CropModel>> fetchFavorites() async {
    final crops = <String, CropModel>{};
    var page = 1;
    var rowsRead = 0;
    while (true) {
      final response = await ApiService.get(
        '$_endpoint?page=$page',
        auth: true,
      );
      if (response is! Map ||
          response['results'] is! List ||
          response['count'] is! int) {
        throw const FormatException('Invalid favourites list.');
      }
      final rows = response['results'] as List;
      for (final row in rows) {
        final crop = _crop(row);
        if (crop.status != 'draft') crops[crop.id] = crop;
      }
      rowsRead += rows.length;
      if (response['next'] == null) return crops.values.toList();
      final next = response['next'];
      if (rows.isEmpty ||
          rowsRead >= response['count'] ||
          next is! String ||
          Uri.tryParse(next)?.queryParameters['page'] != '${page + 1}') {
        throw const FormatException('Invalid favourites pagination.');
      }
      // Use our configured endpoint, never a host supplied by a page link.
      page++;
    }
  }

  static Future<CropModel> addFavorite(String cropId) async {
    final crop = _crop(
      await ApiService.post(_endpoint, {
        'crop_id': int.parse(cropId),
      }, auth: true),
    );
    if (crop.id != cropId || crop.status != 'active') {
      throw const FormatException('Unconfirmed favourite.');
    }
    return crop;
  }

  static Future<void> removeFavorite(String cropId) async {
    await ApiService.delete('$_endpoint$cropId/', auth: true);
  }
}
