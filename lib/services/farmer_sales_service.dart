import '../models/farmer_sales_summary.dart';
import 'api_service.dart';

class FarmerSalesService {
  Future<FarmerSalesSummary> fetch({int months = 6}) async {
    if (months < 1 || months > 12) throw ArgumentError.value(months, 'months');
    final data = await ApiService.get(
      '/farmer/sales-summary/?months=$months',
      auth: true,
    ).timeout(const Duration(seconds: 35));
    final summary = FarmerSalesSummary.fromJson(data);
    if (summary.monthly.length != months) {
      throw const FormatException('Incomplete sales month window');
    }
    return summary;
  }
}
