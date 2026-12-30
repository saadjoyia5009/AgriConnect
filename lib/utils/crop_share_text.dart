import '../config/app_config.dart';
import '../data/pakistan_cities.dart';
import '../models/crop_model.dart';
import '../providers/language_provider.dart';
import 'crop_amount.dart';
import 'delivery_date.dart';

bool canShareCrop(CropModel crop) =>
    crop.status.trim().toLowerCase() == 'active';

// CropSerializer can fall back to a login username for farmer_name. Do not
// publish that value when it is an email or phone number, even in legacy data.
String _publicLabel(String value, String fallback) {
  final text = value.trim();
  if (text.isEmpty ||
      text.contains('@') ||
      RegExp(r'(?:\+?[0-9۰-۹٠-٩][\s().-]*){7,}').hasMatch(text) ||
      text.contains(RegExp(r'[\r\n]'))) {
    return fallback;
  }
  return text;
}

/// Explicit public-field allowlist: never serialize CropModel or descriptions.
String buildCropShareText(
  CropModel crop,
  LanguageProvider language, {
  String appLink = AppConfig.shareLink,
}) {
  final missing = language.t('cropShareNotShared');
  final name = _publicLabel(crop.name, language.t('cropShareListing'));
  final farmer = _publicLabel(crop.farmerName, missing);
  final city = PakistanCities.values.where(
    (city) => city.toLowerCase() == crop.location.trim().toLowerCase(),
  );
  // Never send a free-form farm location: it may be a full private address.
  final location = city.isEmpty ? missing : language.tDynamic(city.first);
  final rawUnit = _publicLabel(
    crop.unit,
    '',
  ).replaceFirst(RegExp(r'^per\s+', caseSensitive: false), '');
  final pack = RegExp(r'^(\d+(?:\.\d+)?)\s+(.+)$').firstMatch(rawUnit);
  final unit = pack == null
      ? language.tDynamic(rawUnit)
      : '${pack[1]} ${language.tDynamic(pack[2]!)}';
  final price = parseCropAmount(crop.price) == null ? '—' : crop.price.trim();
  final quantity = parseCropAmount(crop.quantity) == null
      ? '—'
      : crop.quantity.trim();
  final date = formatDeliveryDate(crop.harvestDate.trim());
  final link = appLink.trim();
  return [
    name,
    '${language.t('price')}: ${language.t('cropShareCurrency')} $price'
        '${unit.isEmpty ? '' : ' ${language.t('per')} $unit'}',
    '${language.t('cropShareAvailable')}: $quantity'
        '${unit.isEmpty ? '' : ' ${pack == null ? '' : '× '}$unit'}',
    '${language.t('cropShareCity')}: $location',
    if (date != '—') '${language.t('harvestDate')}: $date',
    '${language.t('cropShareFarmer')}: $farmer',
    if (link.isNotEmpty) '${language.t('cropShareAppLink')}: $link',
  ].join('\n');
}
