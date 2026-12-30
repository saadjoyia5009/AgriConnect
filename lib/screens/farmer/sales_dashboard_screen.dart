import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

import '../../models/farmer_sales_summary.dart';
import '../../providers/farmer_sales_provider.dart';
import '../../providers/language_provider.dart';
import '../../services/api_service.dart';
import '../../utils/sales_format.dart';

Future<void> openSalesDashboard(BuildContext context) {
  final language = context.read<LanguageProvider>();
  return Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: language,
        child: const SalesDashboardScreen(),
      ),
    ),
  );
}

class SalesDashboardScreen extends StatelessWidget {
  const SalesDashboardScreen({super.key});
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => FarmerSalesProvider()..load(),
    child: const _SalesDashboardView(),
  );
}

class _SalesDashboardView extends StatelessWidget {
  const _SalesDashboardView();
  static const green = Color(0xFF0E5A3C);

  String _failure(Object? error, LanguageProvider lang) {
    if (error is ApiException) {
      return lang.t(switch (error.statusCode) {
        400 => 'salesInvalidMonths',
        401 => 'salesSignIn',
        403 => 'salesForbidden',
        _ => 'salesLoadFailed',
      });
    }
    return lang.t('salesLoadFailed');
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<FarmerSalesProvider>();
    final lang = context.watch<LanguageProvider>();
    final dark = Theme.of(context).brightness == Brightness.dark;
    final data = state.summary;
    return Directionality(
      textDirection: lang.isUrdu ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: dark
            ? const Color(0xFF0B1410)
            : const Color(0xFFF4F8F5),
        appBar: AppBar(
          backgroundColor: dark ? const Color(0xFF15251E) : green,
          foregroundColor: Colors.white,
          title: Text(lang.t('salesDashboard')),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 4),
              child: Wrap(
                spacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(lang.t('salesMonthlyWindow')),
                  for (final months in [6, 12])
                    ChoiceChip(
                      key: ValueKey('sales-months-$months'),
                      label: Text(
                        lang.t('salesMonths').replaceAll('{months}', '$months'),
                      ),
                      selected: state.months == months,
                      onSelected: (_) {
                        if (state.months != months) state.load(months: months);
                      },
                    ),
                ],
              ),
            ),
            Expanded(
              child: state.isLoading
                  ? _loading(context, lang, dark)
                  : RefreshIndicator(
                      onRefresh: state.load,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(18),
                        children: [
                          if (state.error != null || data == null) ...[
                            const SizedBox(height: 40),
                            const Icon(Icons.error_outline, size: 40),
                            const SizedBox(height: 12),
                            Text(
                              _failure(state.error, lang),
                              key: const ValueKey('sales-error'),
                              textAlign: TextAlign.center,
                            ),
                            Center(
                              child: TextButton(
                                onPressed: state.load,
                                child: Text(lang.t('retry')),
                              ),
                            ),
                          ] else ...[
                            _total(context, data, lang),
                            const SizedBox(height: 12),
                            if (data.completedOrders == 0)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 16,
                                ),
                                child: Text(
                                  lang.t('salesEmpty'),
                                  key: const ValueKey('sales-empty'),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            _summary(context, data, lang),
                            const SizedBox(height: 18),
                            _chart(context, data, lang),
                            const SizedBox(height: 18),
                            Text(
                              lang.t('salesTopCrops'),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            Text(lang.t('salesLifetimeCompleted')),
                            const SizedBox(height: 8),
                            if (data.topCrops.isEmpty)
                              Padding(
                                padding: const EdgeInsets.all(16),
                                child: Text(lang.t('salesNoTopCrops')),
                              ),
                            for (final crop in data.topCrops)
                              _crop(context, crop, lang),
                            const SizedBox(height: 12),
                            Text(
                              lang.t('salesMetadataNote'),
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loading(BuildContext context, LanguageProvider lang, bool dark) =>
      Semantics(
        label: lang.t('salesLoading'),
        child: Shimmer.fromColors(
          key: const ValueKey('sales-loading'),
          baseColor: dark ? Colors.grey.shade800 : Colors.grey.shade300,
          highlightColor: dark ? Colors.grey.shade700 : Colors.grey.shade100,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              for (final height in [180.0, 190.0, 280.0, 100.0])
                Container(
                  height: height,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                  ),
                ),
            ],
          ),
        ),
      );

  Widget _total(
    BuildContext context,
    FarmerSalesSummary data,
    LanguageProvider lang,
  ) => Container(
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: green,
      borderRadius: BorderRadius.circular(24),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lang.t('salesCompletedValue'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 19,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          salesMoney(data.completedSalesValue),
          key: const ValueKey('sales-total'),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w900,
          ),
        ),
        Text(
          lang.t('salesLifetime'),
          style: const TextStyle(color: Colors.white70),
        ),
        const SizedBox(height: 12),
        Text(
          lang.t('salesCodNote'),
          style: const TextStyle(color: Colors.white),
        ),
      ],
    ),
  );

  Widget _summary(
    BuildContext context,
    FarmerSalesSummary data,
    LanguageProvider lang,
  ) {
    final change = data.monthChangePercent;
    final changeText = change == null
        ? lang.t(
            data.lastMonth.value == 0
                ? 'salesNoPrevious'
                : 'salesChangeUnavailable',
          )
        : lang.t('salesChange').replaceAll('{change}', salesPercent(change));
    final cards = [
      _metric(
        lang.t('salesThisMonth'),
        salesMoney(data.thisMonth.value),
        '${lang.t('salesOrders')}: ${salesCount(data.thisMonth.orders)}\n$changeText\n'
        '${lang.t('salesLastMonth')}: ${salesMoney(data.lastMonth.value)}',
      ),
      _metric(
        lang.t('salesCompletedOrders'),
        salesCount(data.completedOrders),
        '${lang.t('salesCancelledOrders')}: ${salesCount(data.cancelledOrders)}',
      ),
      _metric(
        lang.t('salesActiveOrders'),
        salesCount(data.activeOrders),
        lang.t('salesActiveNote'),
      ),
      _metric(
        lang.t('salesAverageOrder'),
        salesMoney(data.averageOrderValue),
        lang.t('salesLifetimeCompleted'),
      ),
    ];
    return LayoutBuilder(
      builder: (_, constraints) {
        final width = constraints.maxWidth >= 520
            ? (constraints.maxWidth - 12) / 2
            : constraints.maxWidth;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards) SizedBox(width: width, child: card),
          ],
        );
      },
    );
  }

  Widget _metric(String label, String value, String note) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(
            value,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(note),
        ],
      ),
    ),
  );

  Widget _chart(
    BuildContext context,
    FarmerSalesSummary data,
    LanguageProvider lang,
  ) {
    final peak = data.monthly.fold<double>(
      0,
      (value, month) => math.max(value, month.value),
    );
    final padded = peak * 1.15;
    final maxY = peak == 0 ? 1.0 : (padded.isFinite ? padded : peak);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lang.t('salesMonthlyValue'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(lang.t('salesChartHint')),
            const SizedBox(height: 18),
            LayoutBuilder(
              builder: (_, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: math.max(
                    constraints.maxWidth,
                    data.monthly.length * 70.0 + 100,
                  ),
                  height: 260,
                  child: Semantics(
                    label: data.monthly
                        .map(
                          (month) =>
                              '${month.month}: ${salesMoney(month.value)}, ${lang.t('salesOrders')}: ${month.orders}',
                        )
                        .join('\n'),
                    child: Directionality(
                      textDirection: TextDirection.ltr,
                      child: BarChart(
                        BarChartData(
                          minY: 0,
                          maxY: maxY,
                          borderData: FlBorderData(show: false),
                          gridData: FlGridData(
                            drawVerticalLine: false,
                            horizontalInterval: maxY / 4,
                          ),
                          titlesData: FlTitlesData(
                            topTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            rightTitles: const AxisTitles(
                              sideTitles: SideTitles(showTitles: false),
                            ),
                            leftTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 95,
                                interval: maxY / 4,
                                getTitlesWidget: (value, _) => Text(
                                  salesQuantity(value),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 10),
                                ),
                              ),
                            ),
                            bottomTitles: AxisTitles(
                              sideTitles: SideTitles(
                                showTitles: true,
                                reservedSize: 32,
                                getTitlesWidget: (value, _) {
                                  final index = value.toInt();
                                  if (value != index ||
                                      index < 0 ||
                                      index >= data.monthly.length) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: Text(
                                      data.monthly[index].axisLabel,
                                      key: ValueKey(
                                        'sales-axis-${data.monthly[index].month}',
                                      ),
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                          barTouchData: BarTouchData(
                            touchTooltipData: BarTouchTooltipData(
                              fitInsideHorizontally: true,
                              fitInsideVertically: true,
                              getTooltipItem: (group, index, rod, rodIndex) {
                                final month = data.monthly[group.x];
                                return BarTooltipItem(
                                  '${month.month}\n${salesMoney(month.value)}\n'
                                  '${lang.t('salesOrders')}: ${salesCount(month.orders)}',
                                  const TextStyle(color: Colors.white),
                                );
                              },
                            ),
                          ),
                          barGroups: [
                            for (var i = 0; i < data.monthly.length; i++)
                              BarChartGroupData(
                                x: i,
                                barRods: [
                                  BarChartRodData(
                                    toY: data.monthly[i].value,
                                    width: 24,
                                    color: const Color(0xFF29A66A),
                                    borderRadius: const BorderRadius.vertical(
                                      top: Radius.circular(5),
                                    ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              lang.t('salesHistoryNote'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  Widget _crop(
    BuildContext context,
    TopSalesCrop crop,
    LanguageProvider lang,
  ) => Card(
    key: ValueKey('sales-crop-${crop.cropId}'),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            crop.name == 'Unavailable crop'
                ? lang.t('salesUnavailableCrop')
                : crop.name,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(salesMoney(crop.value)),
          Text('${lang.t('salesOrders')}: ${salesCount(crop.orders)}'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            children: [
              for (final entry in crop.quantityByUnit.entries)
                Chip(
                  label: Text(
                    '${salesQuantity(entry.value)} '
                    '${entry.key == 'unknown' ? lang.t('salesUnknownUnit') : lang.tDynamic(entry.key)}',
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}
