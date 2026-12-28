import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../config/api_config.dart';
import '../models/crop_model.dart';
import '../utils/crop_amount.dart';
import 'api_service.dart';

class CropService {
  static Future<Map<String, dynamic>> fetchFarmerDashboardStats() async {
    final response = await ApiService.client.get(
      Uri.parse('${ApiConfig.baseUrl}/farmer/dashboard-stats/'),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    }

    throw Exception(
      'Failed to load dashboard statistics (${response.statusCode}): '
      '${response.body}',
    );
  }

  static Future<List<dynamic>> fetchFarmerCrops() async {
    final response = await ApiService.client.get(
      Uri.parse('${ApiConfig.baseUrl}/crops/'),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);

      if (decoded is List) {
        return decoded;
      }

      if (decoded is Map<String, dynamic> && decoded['data'] is List) {
        return List<dynamic>.from(decoded['data']);
      }

      if (decoded is Map<String, dynamic> && decoded['results'] is List) {
        return List<dynamic>.from(decoded['results']);
      }

      return [];
    }

    throw Exception(
      'Failed to load farmer crops (${response.statusCode}): '
      '${response.body}',
    );
  }

  static Future<List<dynamic>> fetchMarketplaceCrops() async {
    final response = await ApiService.client.get(
      Uri.parse('${ApiConfig.baseUrl}/crops/marketplace/'),
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);

      if (decoded is List) {
        return decoded;
      }

      if (decoded is Map<String, dynamic> && decoded['data'] is List) {
        return List<dynamic>.from(decoded['data']);
      }

      if (decoded is Map<String, dynamic> && decoded['results'] is List) {
        return List<dynamic>.from(decoded['results']);
      }

      return [];
    }

    throw Exception(
      'Failed to load marketplace crops (${response.statusCode}): '
      '${response.body}',
    );
  }

  static Future<Map<String, dynamic>> addCrop(
    CropModel crop, {
    XFile? imageFile,
    Uint8List? imageBytes,
  }) async {
    _validateCrop(crop);
    final request = http.MultipartRequest(
      'POST',
      Uri.parse('${ApiConfig.baseUrl}/crops/'),
    );

    request.fields.addAll({
      'name': crop.name.trim(),
      'category': _cleanCategory(crop.category),
      'description': crop.description.trim(),
      'quantity': crop.quantity.trim(),
      'unit': _cleanUnit(crop.unit),
      'price_per_unit': crop.price.trim(),
      'farm_location': crop.location.trim(),
      'estimated_harvest_date': _formatDate(crop.harvestDate),
      'is_organic': crop.isOrganic.toString(),
      'is_delivery_available': crop.isReadyToShip.toString(),
      'is_premium_grade': crop.isPremiumGrade.toString(),
      'status': _cleanStatus(crop.status),
    });

    await _attachImage(
      request: request,
      imageFile: imageFile,
      imageBytes: imageBytes,
    );

    print('Crop URL: ${ApiConfig.baseUrl}/crops/');
    print('Crop fields: ${request.fields}');
    print('Crop image name: ${imageFile?.name}');

    final streamedResponse = await ApiService.client.send(request);
    final response = await http.Response.fromStream(streamedResponse);

    print('Crop add status: ${response.statusCode}');
    print('Crop add response: ${response.body}');

    if (response.statusCode == 201 || response.statusCode == 200) {
      final decoded = json.decode(response.body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      throw Exception('Invalid crop response format.');
    }

    throw Exception(_validationError(response));
  }

  static Future<Map<String, dynamic>> updateCrop(
    CropModel crop, {
    required CropModel originalCrop,
    XFile? imageFile,
    Uint8List? imageBytes,
  }) async {
    final request = http.MultipartRequest(
      'PATCH',
      Uri.parse('${ApiConfig.baseUrl}/crops/${crop.id}/'),
    );

    request.fields.addAll(buildUpdateFields(crop, originalCrop));

    await _attachImage(
      request: request,
      imageFile: imageFile,
      imageBytes: imageBytes,
    );

    final streamedResponse = await ApiService.client.send(request);
    final response = await http.Response.fromStream(streamedResponse);

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);

      if (decoded is Map<String, dynamic>) {
        return decoded;
      }

      throw Exception('Invalid crop response format.');
    }

    throw Exception(_validationError(response));
  }

  static String _validationError(http.Response response) {
    try {
      final data = json.decode(response.body);
      if (data is Map && data.isNotEmpty) {
        final value = data.values.first;
        if (value is List && value.isNotEmpty) return value.first.toString();
        if (value is String) return value;
      }
    } catch (_) {}
    return 'Unable to save crop. Please check your details and try again.';
  }

  static Future<void> deleteCrop(String id) async {
    final response = await ApiService.client.delete(
      Uri.parse('${ApiConfig.baseUrl}/crops/$id/'),
    );

    if (response.statusCode != 204 && response.statusCode != 200) {
      throw ApiException(
        response.statusCode,
        response.statusCode == 409
            ? 'This crop cannot be deleted because it has inquiry or order history.'
            : 'Unable to delete this crop. Please try again.',
      );
    }
  }

  static const _maxImageBytes = 5 * 1024 * 1024;
  static const _invalidImage = 'Upload a valid JPEG, PNG, or WebP image.';

  static Future<void> _checkImage(Uint8List bytes) async {
    if (bytes.length > _maxImageBytes) {
      throw Exception('Image must be at most 5 MB.');
    }
    if (bytes.length < 12) throw Exception(_invalidImage);
    final header = String.fromCharCodes(bytes, 0, 12);
    if (!header.startsWith('\xff\xd8\xff') &&
        !header.startsWith('\x89PNG\r\n\x1a\n') &&
        !(header.startsWith('RIFF') && header.startsWith('WEBP', 8))) {
      throw Exception(_invalidImage);
    }
    // A matching header alone does not guarantee a readable image.
    ui.Codec? codec;
    try {
      codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 1,
        targetHeight: 1,
      );
      final frame = await codec.getNextFrame();
      frame.image.dispose();
    } catch (_) {
      throw Exception(_invalidImage);
    } finally {
      codec?.dispose();
    }
  }

  static Future<Uint8List> readCropImage(XFile image) async {
    if (await image.length() > _maxImageBytes) {
      throw Exception('Image must be at most 5 MB.');
    }
    final bytes = await image.readAsBytes();
    await _checkImage(bytes);
    return bytes;
  }

  static Future<void> _attachImage({
    required http.MultipartRequest request,
    XFile? imageFile,
    Uint8List? imageBytes,
  }) async {
    if (imageFile == null) {
      return;
    }

    final bytes = imageBytes ?? await readCropImage(imageFile);
    if (imageBytes != null) await _checkImage(bytes);

    request.files.add(
      http.MultipartFile.fromBytes('image', bytes, filename: imageFile.name),
    );
  }

  static String _cleanCategory(String value) {
    final category = value.trim().toLowerCase();

    const validCategories = {
      'vegetables',
      'fruits',
      'grains',
      'pulses',
      'cotton',
      'sugarcane',
      'other',
    };

    if (validCategories.contains(category)) {
      return category;
    }

    return 'other';
  }

  static void _validateCrop(CropModel crop) {
    final price = parseCropAmount(crop.price);
    final quantity = parseCropAmount(crop.quantity);
    if (price == null || price <= 0) {
      throw Exception(
        'Enter a price from 0.01 to 99999999.99 with up to two decimal places.',
      );
    }
    if (quantity == null) {
      throw Exception(
        'Enter stock from 0 to 99999999.99 with up to two decimal places.',
      );
    }
    final status = _cleanStatus(crop.status);
    if (status == 'active' && quantity == 0) {
      throw Exception('Active crops must have positive stock.');
    }
    if (status == 'sold_out' && quantity != 0) {
      throw Exception('Sold-out crops must have zero stock.');
    }
  }

  static String _cleanUnit(String value) {
    final unit = value.replaceAll(RegExp(r'[^a-zA-Z]'), '').toLowerCase();

    const validUnits = {'kg', 'ton', 'box', 'bundle', 'bag'};

    if (validUnits.contains(unit)) {
      return unit;
    }

    return 'kg';
  }

  static String _formatDate(String date) {
    final cleanDate = date.trim();

    if (cleanDate.isEmpty || cleanDate == 'dd/mm/yyyy') {
      return '';
    }

    if (cleanDate.contains('/')) {
      final parts = cleanDate.split('/');

      if (parts.length == 3) {
        final day = parts[0].padLeft(2, '0');
        final month = parts[1].padLeft(2, '0');
        final year = parts[2];

        return '$year-$month-$day';
      }
    }

    return cleanDate;
  }

  static String _cleanStatus(String status) {
    final value = status.trim().toLowerCase();

    if (value == 'sold out' || value == 'sold_out') {
      return 'sold_out';
    }

    if (value == 'draft' || value == 'active') return value;
    throw Exception('Select a valid crop status.');
  }

  /// Builds the partial-update payload accepted by the crop PATCH endpoint.
  ///
  /// Equivalent decimals (for example, 10 and 10.00) must not overwrite
  /// stock or price that may have changed since the form was opened.
  static Map<String, String> buildUpdateFields(
    CropModel crop,
    CropModel originalCrop,
  ) {
    _validateCrop(crop);
    final fields = <String, String>{};

    void addIfChanged(String key, String value, String originalValue) {
      if (value != originalValue) {
        fields[key] = value;
      }
    }

    addIfChanged('name', crop.name.trim(), originalCrop.name.trim());
    addIfChanged(
      'category',
      _cleanCategory(crop.category),
      _cleanCategory(originalCrop.category),
    );
    addIfChanged(
      'description',
      crop.description.trim(),
      originalCrop.description.trim(),
    );
    if (parseCropAmount(crop.quantity) !=
        parseCropAmount(originalCrop.quantity)) {
      fields['quantity'] = crop.quantity.trim();
    }
    addIfChanged('unit', _cleanUnit(crop.unit), _cleanUnit(originalCrop.unit));
    if (parseCropAmount(crop.price) != parseCropAmount(originalCrop.price)) {
      fields['price_per_unit'] = crop.price.trim();
    }
    addIfChanged(
      'farm_location',
      crop.location.trim(),
      originalCrop.location.trim(),
    );
    addIfChanged(
      'estimated_harvest_date',
      _formatDate(crop.harvestDate),
      _formatDate(originalCrop.harvestDate),
    );
    addIfChanged(
      'status',
      _cleanStatus(crop.status),
      _cleanStatus(originalCrop.status),
    );

    if (crop.isOrganic != originalCrop.isOrganic) {
      fields['is_organic'] = crop.isOrganic.toString();
    }
    if (crop.isReadyToShip != originalCrop.isReadyToShip) {
      fields['is_delivery_available'] = crop.isReadyToShip.toString();
    }
    if (crop.isPremiumGrade != originalCrop.isPremiumGrade) {
      fields['is_premium_grade'] = crop.isPremiumGrade.toString();
    }

    return fields;
  }
}
