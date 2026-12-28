import 'package:agriconnect/models/crop_model.dart';
import 'package:agriconnect/services/crop_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final originalCrop = CropModel(
    id: 'crop-1',
    name: 'Old crop name',
    imageUrl: 'https://example.com/crop.jpg',
    quantity: '500',
    price: '1200',
    unit: 'per 40 kg',
    category: 'vegetables',
    status: 'active',
    isOrganic: false,
    isReadyToShip: false,
    isPremiumGrade: true,
    location: 'Faisalabad',
    description: 'Fresh crop',
    harvestDate: '20/06/2026',
  );

  test('name-only edit keeps non-default crop values out of the PATCH', () {
    final editedCrop = originalCrop.copyWith(name: 'Updated crop name');

    expect(editedCrop.unit, 'per 40 kg');
    expect(editedCrop.isOrganic, isFalse);
    expect(editedCrop.isReadyToShip, isFalse);
    expect(editedCrop.isPremiumGrade, isTrue);

    expect(CropService.buildUpdateFields(editedCrop, originalCrop), {
      'name': 'Updated crop name',
    });
  });

  test('price-only edit sends only the API price field', () {
    final editedCrop = originalCrop.copyWith(price: '1250');

    expect(CropService.buildUpdateFields(editedCrop, originalCrop), {
      'price_per_unit': '1250',
    });
  });
}
