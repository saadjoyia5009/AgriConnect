import '../../providers/language_provider.dart';
import '../../services/api_service.dart';

String marketText(LanguageProvider lang, String key) {
  const labels = <String, List<String>>{
    'filters': ['Filters', 'فلٹرز'],
    'category': ['Category', 'قسم'],
    'city': ['City', 'شہر'],
    'allCities': ['All cities', 'تمام شہر'],
    'price': ['Price (PKR per listed unit)', 'قیمت (روپے فی درج اکائی)'],
    'units': [
      'Prices use each crop’s listed unit (kg, ton, box, bundle or bag).',
      'قیمت ہر فصل کی درج اکائی (کلو، ٹن، ڈبہ، گٹھا یا بوری) کے مطابق ہے۔',
    ],
    'min_price': ['Minimum price', 'کم از کم قیمت'],
    'max_price': ['Maximum price', 'زیادہ سے زیادہ قیمت'],
    'harvest': ['Harvest date', 'کٹائی کی تاریخ'],
    'harvest_from': ['Harvest from', 'کٹائی کی ابتدائی تاریخ'],
    'harvest_to': ['Harvest to', 'کٹائی کی آخری تاریخ'],
    'today': ['Today', 'آج'],
    'week': ['Next 7 days', 'اگلے ۷ دن'],
    'month': ['Next 30 days', 'اگلے ۳۰ دن'],
    'min_rating': ['Minimum farmer rating', 'کسان کی کم از کم ریٹنگ'],
    'any': ['Any', 'کوئی بھی'],
    'apply': ['Apply', 'لاگو کریں'],
    'reset': ['Reset', 'ری سیٹ کریں'],
    'retry': ['Retry', 'دوبارہ کوشش کریں'],
    'more': ['Load more', 'مزید دکھائیں'],
    'loading': ['Loading crops', 'فصلیں لوڈ ہو رہی ہیں'],
    'empty': [
      'No crops match your filters',
      'آپ کے فلٹرز کے مطابق کوئی فصل نہیں ملی',
    ],
    'error': [
      'Unable to load crops. Please try again.',
      'فصلیں لوڈ نہیں ہو سکیں۔ دوبارہ کوشش کریں۔',
    ],
    'validation': [
      'Please check your filters.',
      'براہ کرم اپنے فلٹرز چیک کریں۔',
    ],
    'priceInvalid': [
      'Enter 0 to 99999999.99 with up to two decimal places.',
      '۰ سے ۹۹۹۹۹۹۹۹٫۹۹ تک قیمت، زیادہ سے زیادہ دو اعشاری ہندسوں کے ساتھ درج کریں۔',
    ],
    'priceOrder': [
      'Maximum price must be at least the minimum price.',
      'زیادہ سے زیادہ قیمت کم از کم قیمت سے کم نہیں ہو سکتی۔',
    ],
    'dateOrder': [
      'End date must be on or after the start date.',
      'آخری تاریخ ابتدائی تاریخ سے پہلے نہیں ہو سکتی۔',
    ],
    'newest': ['Newest', 'تازہ ترین'],
    'topRated': ['Top Rated', 'بہترین ریٹنگ'],
    'search': ['Search', 'تلاش'],
    'vegetables': ['Vegetables', 'سبزیاں'],
    'fruits': ['Fruits', 'پھل'],
    'grains': ['Grains', 'اناج'],
    'pulses': ['Pulses', 'دالیں'],
    'cotton': ['Cotton', 'کپاس'],
    'sugarcane': ['Sugarcane', 'گنا'],
    'other': ['Other', 'دیگر'],
  };
  return labels[key]?[lang.isUrdu ? 1 : 0] ?? key;
}

String marketplaceError(LanguageProvider lang, Object error) {
  if (error is ApiException && error.statusCode < 500) {
    return '${marketText(lang, error.statusCode == 400 ? 'validation' : 'error')}\n${error.message}';
  }
  return marketText(lang, 'error');
}
