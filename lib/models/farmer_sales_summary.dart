// Strictly parse the read-only sales-summary contract; malformed data must not
// become a misleading zero-sales success state.
Map<String, dynamic> _object(dynamic value) {
  if (value is! Map<String, dynamic>) {
    throw const FormatException('Invalid sales object');
  }
  return value;
}

double _number(dynamic value) {
  if (value is! num || !value.isFinite || value < 0) {
    throw const FormatException('Invalid sales number');
  }
  return value.toDouble();
}

int _count(dynamic value) {
  final number = _number(value);
  if (number != number.truncateToDouble()) {
    throw const FormatException('Invalid sales count');
  }
  return value is int ? value : number.toInt();
}

class SalesPeriod {
  const SalesPeriod({required this.value, required this.orders});
  final double value;
  final int orders;
  factory SalesPeriod.fromJson(dynamic json) {
    final data = _object(json);
    return SalesPeriod(
      value: _number(data['value']),
      orders: _count(data['orders']),
    );
  }
}

class MonthlySales extends SalesPeriod {
  const MonthlySales({
    required this.month,
    required super.value,
    required super.orders,
  });
  final String month;
  String get axisLabel => '${month.substring(5)}/${month.substring(2, 4)}';
  factory MonthlySales.fromJson(dynamic json) {
    final data = _object(json);
    final month = data['month'];
    if (month is! String ||
        !RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month)) {
      throw const FormatException('Invalid sales month');
    }
    return MonthlySales(
      month: month,
      value: _number(data['value']),
      orders: _count(data['orders']),
    );
  }
}

class TopSalesCrop extends SalesPeriod {
  const TopSalesCrop({
    required this.cropId,
    required this.name,
    required this.quantityByUnit,
    required super.value,
    required super.orders,
  });
  final int cropId;
  final String name;
  final Map<String, double> quantityByUnit;
  factory TopSalesCrop.fromJson(dynamic json) {
    final data = _object(json);
    if (data['name'] is! String) {
      throw const FormatException('Invalid sales crop');
    }
    final quantities = _object(data['quantity_by_unit']);
    return TopSalesCrop(
      cropId: _count(data['crop_id']),
      name: data['name'],
      value: _number(data['value']),
      orders: _count(data['orders']),
      quantityByUnit: Map.unmodifiable(
        quantities.map((unit, value) => MapEntry(unit, _number(value))),
      ),
    );
  }
}

class FarmerSalesSummary {
  const FarmerSalesSummary({
    required this.currency,
    required this.completedSalesValue,
    required this.completedOrders,
    required this.activeOrders,
    required this.cancelledOrders,
    required this.averageOrderValue,
    required this.thisMonth,
    required this.lastMonth,
    required this.monthly,
    required this.topCrops,
  });
  final String currency;
  final double completedSalesValue, averageOrderValue;
  final int completedOrders, activeOrders, cancelledOrders;
  final SalesPeriod thisMonth, lastMonth;
  final List<MonthlySales> monthly;
  final List<TopSalesCrop> topCrops;

  double? get monthChangePercent {
    if (lastMonth.value == 0) return thisMonth.value == 0 ? 0 : null;
    final change = (thisMonth.value / lastMonth.value - 1) * 100;
    return change.isFinite ? change : null;
  }

  factory FarmerSalesSummary.fromJson(dynamic json) {
    final data = _object(json);
    if (data['currency'] != 'PKR' ||
        data['monthly'] is! List ||
        data['top_crops'] is! List) {
      throw const FormatException('Invalid sales summary');
    }
    final totals = _object(data['totals']);
    final monthly = (data['monthly'] as List)
        .map(MonthlySales.fromJson)
        .toList();
    for (var i = 1; i < monthly.length; i++) {
      if (monthly[i].month.compareTo(monthly[i - 1].month) <= 0) {
        throw const FormatException('Invalid monthly sales order');
      }
    }
    return FarmerSalesSummary(
      currency: data['currency'],
      completedSalesValue: _number(totals['completed_sales_value']),
      completedOrders: _count(totals['completed_orders']),
      activeOrders: _count(totals['active_orders']),
      cancelledOrders: _count(totals['cancelled_orders']),
      averageOrderValue: _number(totals['average_order_value']),
      thisMonth: SalesPeriod.fromJson(data['this_month']),
      lastMonth: SalesPeriod.fromJson(data['last_month']),
      monthly: List.unmodifiable(monthly),
      topCrops: List.unmodifiable(
        (data['top_crops'] as List).map(TopSalesCrop.fromJson),
      ),
    );
  }
}
