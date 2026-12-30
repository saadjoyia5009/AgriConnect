import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/models/farmer_sales_summary.dart';
import 'package:agriconnect/providers/farmer_sales_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/farmer/sales_dashboard_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/farmer_sales_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/utils/sales_format.dart';
import 'package:agriconnect/widgets/farmer_dashboard/quick_actions.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> summary({int months = 6, bool empty = false}) => {
  'currency': 'PKR',
  'totals': <String, dynamic>{
    'completed_sales_value': empty ? 0 : 150000.75,
    'completed_orders': empty ? 0 : 10,
    'active_orders': 3,
    'cancelled_orders': 2,
    'average_order_value': empty ? 0.0 : 15000.08,
  },
  'this_month': {'value': empty ? 0.0 : 50000, 'orders': empty ? 0 : 2},
  'last_month': {'value': empty ? 0 : 25000.0, 'orders': empty ? 0 : 1},
  'monthly': List.generate(months, (i) {
    final date = DateTime(2027, 2 - months + i);
    return {
      'month': '${date.year}-${date.month.toString().padLeft(2, '0')}',
      'value': empty
          ? 0
          : (i == months - 1
                ? 50000.0
                : i == months - 2
                ? 25000
                : 0.0),
      'orders': empty
          ? 0
          : (i == months - 1
                ? 2
                : i == months - 2
                ? 1
                : 0),
    };
  }),
  'top_crops': empty
      ? []
      : [
          {
            'crop_id': 11,
            'name': 'Wheat',
            'value': 100000,
            'orders': 6,
            'quantity_by_unit': {'kg': 12.5, 'ton': 2},
          },
          {
            'crop_id': 12,
            'name': 'Wheat',
            'value': 50000.75,
            'orders': 4,
            'quantity_by_unit': {'kg': 8},
          },
        ],
};
http.Response reply(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

class ControlledSales extends FarmerSalesService {
  final requests = <int>[];
  final pending = <Completer<FarmerSalesSummary>>[];
  @override
  Future<FarmerSalesSummary> fetch({int months = 6}) {
    requests.add(months);
    final result = Completer<FarmerSalesSummary>();
    pending.add(result);
    return result.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;
  late List<http.Request> requests;
  setUp(() {
    original = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'isolated-test-token',
    });
    SharedPreferences.setMockInitialValues({});
    requests = [];
  });
  tearDown(() {
    ApiService.client.close();
    ApiService.client = original;
  });
  void install(Future<http.Response> Function(http.Request) handler) {
    ApiService.client = SessionClient(
      MockClient((request) async {
        requests.add(request);
        expect(request.method, 'GET');
        expect(request.url.path, '/api/farmer/sales-summary/');
        return handler(request);
      }),
    );
  }

  Widget host({bool urdu = false, Widget? child}) => MaterialApp(
    home: ChangeNotifierProvider(
      create: (_) =>
          LanguageProvider(initialLocale: Locale(urdu ? 'ur' : 'en')),
      child: child ?? const SalesDashboardScreen(),
    ),
  );

  test(
    'int/double contract preserves lifetime, chronological zero months and separate crop units',
    () {
      final parsed = FarmerSalesSummary.fromJson(summary());
      expect(parsed.completedSalesValue, 150000.75);
      expect(parsed.averageOrderValue, 15000.08);
      expect(parsed.completedOrders, 10);
      expect(parsed.activeOrders, 3);
      expect(parsed.cancelledOrders, 2);
      expect(parsed.monthly.length, 6);
      expect(parsed.monthly.first.month, '2026-08');
      expect(parsed.monthly.first.value, 0);
      expect(parsed.monthly.last.axisLabel, '01/27');
      expect(parsed.topCrops.map((crop) => crop.cropId), [11, 12]);
      expect(parsed.topCrops.first.quantityByUnit, {'kg': 12.5, 'ton': 2.0});
      expect(parsed.monthChangePercent, 100);
      expect(salesMoney(150000.75), 'Rs. 150,000.75');
      expect(salesQuantity(12000.5), '12,000.5');
      expect(salesCount(12000), '12,000');
    },
  );

  test(
    'percentage handles zero base, zero/zero, decrease and extreme numbers',
    () {
      var data = summary();
      data['last_month'] = {'value': 0, 'orders': 0};
      expect(FarmerSalesSummary.fromJson(data).monthChangePercent, isNull);
      data['this_month'] = {'value': 0, 'orders': 0};
      expect(FarmerSalesSummary.fromJson(data).monthChangePercent, 0);
      data = summary();
      data['this_month'] = {'value': 12500.0, 'orders': 1};
      expect(FarmerSalesSummary.fromJson(data).monthChangePercent, -50);
      data['this_month'] = {'value': 1e308, 'orders': 1};
      data['last_month'] = {'value': 0.01, 'orders': 1};
      expect(FarmerSalesSummary.fromJson(data).monthChangePercent, isNull);
    },
  );

  test(
    'malformed money/count/currency and missing fields are errors, not zero sales',
    () {
      for (final value in ['100', null, double.nan, double.infinity, -1]) {
        final data = summary();
        (data['totals'] as Map)['completed_sales_value'] = value;
        expect(() => FarmerSalesSummary.fromJson(data), throwsFormatException);
      }
      final fraction = summary();
      (fraction['totals'] as Map)['completed_orders'] = 1.5;
      expect(
        () => FarmerSalesSummary.fromJson(fraction),
        throwsFormatException,
      );
      final otherCurrency = summary()..['currency'] = 'USD';
      expect(
        () => FarmerSalesSummary.fromJson(otherCurrency),
        throwsFormatException,
      );
      expect(
        () => FarmerSalesSummary.fromJson({'currency': 'PKR'}),
        throwsFormatException,
      );
    },
  );

  test(
    'authenticated exact path, months=1 and missing monthly entries',
    () async {
      install((request) async {
        expect(request.headers['authorization'], 'Bearer isolated-test-token');
        expect(request.url.queryParameters, {'months': '1'});
        return reply(summary(months: 1));
      });
      final data = await FarmerSalesService().fetch(months: 1);
      expect(data.lastMonth.value, 25000);
      expect(data.monthly.length, 1);
      expect(data.completedSalesValue, 150000.75);
      await expectLater(
        FarmerSalesService().fetch(months: 13),
        throwsArgumentError,
      );
      expect(requests.length, 1);
      install((_) async => reply(summary(months: 1)));
      await expectLater(FarmerSalesService().fetch(), throwsFormatException);
    },
  );

  test(
    'duplicate requests coalesce, latest window wins, disposed replies ignored',
    () async {
      final service = ControlledSales();
      final provider = FarmerSalesProvider(service: service);
      final old = provider.load();
      final duplicate = provider.load();
      final latest = provider.load(months: 12);
      expect(service.requests, [6, 12]);
      service.pending[1].complete(
        FarmerSalesSummary.fromJson(summary(months: 12)),
      );
      await latest;
      service.pending[0].completeError(const ApiException(403, 'old error'));
      await Future.wait([old, duplicate]);
      expect(provider.months, 12);
      expect(provider.summary!.monthly.length, 12);
      expect(provider.error, isNull);
      final closing = provider.load();
      provider.dispose();
      service.pending[2].complete(FarmerSalesSummary.fromJson(summary()));
      await closing;
    },
  );

  test(
    'failed refresh clears stale totals and retry uses selected window',
    () async {
      final service = ControlledSales();
      final provider = FarmerSalesProvider(service: service);
      final first = provider.load(months: 12);
      service.pending[0].complete(
        FarmerSalesSummary.fromJson(summary(months: 12)),
      );
      await first;
      final failed = provider.load();
      expect(provider.summary, isNull);
      service.pending[1].completeError(const ApiException(500, 'server'));
      await failed;
      expect(provider.error, isA<ApiException>());
      expect(provider.summary, isNull);
      final retry = provider.load();
      service.pending[2].complete(
        FarmerSalesSummary.fromJson(summary(months: 12)),
      );
      await retry;
      expect(service.requests, [12, 12, 12]);
      expect(provider.error, isNull);
      provider.dispose();
    },
  );

  Future<void> scrollTo(WidgetTester tester, Finder finder) async {
    await tester.scrollUntilVisible(
      finder,
      350,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 30,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'skeleton, real totals, zero-month chart, toggle and separate top crop rows',
    (tester) async {
      tester.view.physicalSize = const Size(800, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final pending = Completer<http.Response>();
      install(
        (request) async =>
            requests.length == 1 ? pending.future : reply(summary(months: 12)),
      );
      await tester.pumpWidget(host());
      await tester.pump();
      expect(find.byKey(const ValueKey('sales-loading')), findsOneWidget);
      expect(find.byKey(const ValueKey('sales-total')), findsNothing);
      pending.complete(reply(summary()));
      await tester.pumpAndSettle();
      expect(find.text('Completed sales value'), findsOneWidget);
      expect(find.text('Rs. 150,000.75'), findsOneWidget);
      expect(
        find.textContaining('not confirmed payments or profit'),
        findsOneWidget,
      );
      expect(find.textContaining('+100% vs last month'), findsOneWidget);
      await scrollTo(tester, find.byType(BarChart));
      var chart = tester.widget<BarChart>(find.byType(BarChart));
      expect(chart.data.barGroups.length, 6);
      expect(chart.data.barGroups.first.barRods.single.toY, 0);
      expect(find.byKey(const ValueKey('sales-axis-2026-08')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sales-months-12')));
      await tester.pumpAndSettle();
      expect(requests.map((r) => r.url.queryParameters['months']), ['6', '12']);
      await scrollTo(tester, find.byType(BarChart));
      chart = tester.widget<BarChart>(find.byType(BarChart));
      expect(chart.data.barGroups.length, 12);
      await scrollTo(tester, find.byKey(const ValueKey('sales-crop-12')));
      expect(find.byKey(const ValueKey('sales-crop-11')), findsOneWidget);
      expect(find.text('Wheat'), findsNWidgets(2));
      expect(find.text('12.5 Kg'), findsOneWidget);
      expect(find.text('2 Ton'), findsOneWidget);
      expect(find.text('14.5 Kg'), findsNothing);
    },
  );

  testWidgets('zero sales still display active orders and six zero months', (
    tester,
  ) async {
    install((_) async => reply(summary(empty: true)));
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(find.text('No completed sales yet'), findsOneWidget);
    expect(find.textContaining('0% vs last month'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    await scrollTo(tester, find.byType(BarChart));
    final chart = tester.widget<BarChart>(find.byType(BarChart));
    expect(chart.data.maxY, greaterThan(0));
    expect(
      chart.data.barGroups.every((bar) => bar.barRods.single.toY == 0),
      isTrue,
    );
  });

  testWidgets('no previous sales shows meaningful text instead of Infinity', (
    tester,
  ) async {
    final data = summary()..['last_month'] = {'value': 0, 'orders': 0};
    install((_) async => reply(data));
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No completed sales last month'),
      findsOneWidget,
    );
    expect(find.textContaining('Infinity'), findsNothing);
    expect(find.textContaining('NaN'), findsNothing);
  });

  for (final entry in {
    400:
        'Month range must be an integer between 1 and 12. Choose a range and retry.',
    401: 'Please sign in again to view your sales.',
    403: 'Sales are available only to an active farmer account.',
    500: 'Unable to load sales. Check your connection and try again.',
  }.entries) {
    testWidgets('${entry.key} shows readable error without fabricated totals', (
      tester,
    ) async {
      install(
        (_) async => reply({
          'months': ['Must be an integer between 1 and 12.'],
        }, entry.key),
      );
      await tester.pumpWidget(host());
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.byKey(const ValueKey('sales-total')), findsNothing);
      expect(find.byKey(const ValueKey('sales-empty')), findsNothing);
    });
  }

  testWidgets('retry and pull-to-refresh reload without changing API shape', (
    tester,
  ) async {
    install(
      (_) async => requests.length == 1
          ? reply({'detail': 'server'}, 500)
          : reply(summary()),
    );
    await tester.pumpWidget(host());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('sales-total')), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, 350));
    await tester.pumpAndSettle();
    expect(requests.length, 3);
    expect(
      requests.every((r) => r.url.queryParameters['months'] == '6'),
      isTrue,
    );
  });

  testWidgets(
    'Urdu quick action captures route language; new page fits 320px and returns',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      install((_) async => reply(summary()));
      await tester.pumpWidget(
        host(
          urdu: true,
          child: Scaffold(
            body: SingleChildScrollView(
              child: QuickActions(
                addCropTitle: 'Add',
                addCropSubtitle: '',
                myCropsTitle: 'Crops',
                myCropsSubtitle: '',
                pricePredictionTitle: 'Prices',
                pricePredictionSubtitle: '',
                weatherTitle: 'Weather',
                weatherSubtitle: '',
                cardColor: Colors.white,
                textColor: Colors.black,
                subTextColor: Colors.grey,
                onMyCropsTap: () {},
              ),
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('فروخت کا ڈیش بورڈ'));
      await tester.tap(find.text('فروخت کا ڈیش بورڈ'));
      await tester.pumpAndSettle();
      expect(find.byType(SalesDashboardScreen), findsOneWidget);
      expect(find.text('مکمل سودوں کی مالیت'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(Scaffold).last)),
        TextDirection.rtl,
      );
      await scrollTo(tester, find.byType(BarChart));
      await scrollTo(tester, find.byKey(const ValueKey('sales-crop-12')));
      expect(find.text('12.5 کلو'), findsOneWidget);
      expect(find.text('2 ٹن'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(QuickActions), findsOneWidget);
    },
  );
}
