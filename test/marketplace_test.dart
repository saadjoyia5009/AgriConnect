import 'dart:async';
import 'dart:convert';
import 'package:agriconnect/app.dart';
import 'package:agriconnect/models/marketplace_query.dart';
import 'package:agriconnect/providers/buyer_favorite_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/providers/marketplace_provider.dart';
import 'package:agriconnect/screens/buyer/buyer_browse_screen.dart';
import 'package:agriconnect/screens/buyer/buyer_dashboard_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/crop_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/widgets/marketplace/marketplace_filter_sheet.dart';
import 'package:agriconnect/widgets/marketplace/marketplace_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> crop(int id) => {
  'id': id,
  'name': 'Wheat $id',
  'price_per_unit': '45.00',
  'unit': 'kg',
  'quantity': '10',
  'category': 'grains',
  'status': 'active',
  'avg_rating': 4.5,
  'rating_count': 8,
};
http.Response response(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);
http.Response page(List<int> ids, {int? count, bool next = false}) => response({
  'count': count ?? ids.length,
  'results': ids.map(crop).toList(),
  'next': next
      ? 'https://untrusted.example/api/crops/marketplace/?page=2'
      : null,
  'previous': null,
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;
  late List<http.Request> requests;
  setUp(() {
    original = ApiService.client;
    requests = [];
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'access_token': 'test-access'});
  });
  tearDown(() {
    ApiService.client.close();
    ApiService.client = original;
  });
  void install(Future<http.Response> Function(http.Request) handle) {
    ApiService.client = SessionClient(
      MockClient((request) {
        requests.add(request);
        expectSync(request.headers['authorization'], 'Bearer test-access');
        return handle(request);
      }),
    );
  }

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    bool urdu = false,
  }) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) =>
                LanguageProvider(initialLocale: Locale(urdu ? 'ur' : 'en')),
          ),
          ChangeNotifierProvider(create: (_) => BuyerFavoriteProvider()),
        ],
        child: MaterialApp(
          locale: Locale(urdu ? 'ur' : 'en'),
          supportedLocales: const [Locale('en'), Locale('ur')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  test(
    'query sends exact contract parameters, trims text, omits blanks and forbidden keys',
    () async {
      install((r) async => page([1], count: 25, next: true));
      final query = MarketplaceQuery(
        search: '  wheat  ',
        ordering: '-rating',
        filters: {
          'category': 'grains',
          'city': ' Multan ',
          'min_price': '0',
          'max_price': '10.50',
          'harvest_from': '2027-01-01',
          'harvest_to': '2027-01-07',
          'min_rating': '4.5',
          'in_stock': 'false',
          'unknown': 'x',
        },
      );
      final result = await CropService.fetchMarketplaceCrops(query: query);
      expect(requests.single.url.queryParameters, {
        'search': 'wheat',
        'category': 'grains',
        'city': 'Multan',
        'min_price': '0',
        'max_price': '10.50',
        'harvest_from': '2027-01-01',
        'harvest_to': '2027-01-07',
        'min_rating': '4.5',
        'ordering': '-rating',
        'page': '1',
        'page_size': '20',
      });
      expect(result.count, 25);
      expect(result.hasNext, isTrue);
      expect(result.crops.single.avgRating, 4.5);
      expect(query.filterCount, 5);
      expect(
        MarketplaceQuery(
          filters: {'city': '  '},
        ).parameters(1).containsKey('city'),
        isFalse,
      );
      expect(
        () => MarketplaceQuery(ordering: 'recommended'),
        throwsArgumentError,
      );
    },
  );

  test(
    'paginated results required; broken response is an error, not an empty marketplace',
    () async {
      install(
        (r) async => response({
          'data': [crop(1)],
        }),
      );
      final provider = MarketplaceProvider();
      addTearDown(provider.dispose);
      await provider.refresh();
      expect(provider.error, isA<FormatException>());
      expect(provider.crops, isEmpty);
    },
  );

  test(
    'load more deduplicates, prevents duplicates, keeps rows on failure and retries same page',
    () async {
      final release = Completer<void>();
      var page2Calls = 0;
      install((r) async {
        expect(r.url.host, isNot('untrusted.example'));
        if (r.url.queryParameters['page'] == '1') {
          return page([1], count: 3, next: true);
        }
        page2Calls++;
        if (page2Calls == 1) {
          await release.future;
          return response({'detail': 'Unavailable'}, 503);
        }
        return page([1, 2, 3], count: 3);
      });
      final provider = MarketplaceProvider();
      addTearDown(provider.dispose);
      await provider.refresh();
      final pending = provider.loadMore();
      await provider.loadMore();
      release.complete();
      await pending;
      expect(page2Calls, 1);
      expect(provider.moreError, isNotNull);
      expect(provider.crops.map((c) => c.id), ['1']);
      await provider.loadMore();
      expect(page2Calls, 2);
      expect(provider.crops.map((c) => c.id), ['1', '2', '3']);
      expect(provider.hasNext, isFalse);
      await provider.loadMore();
      expect(page2Calls, 2);
    },
  );

  test(
    'filter and sort changes reset page; stale page success and error cannot overwrite latest',
    () async {
      final old = Completer<http.Response>();
      final oldMore = Completer<http.Response>();
      install((r) async {
        if (r.url.queryParameters['city'] == 'Old') return old.future;
        if (r.url.queryParameters['page'] == '2') return oldMore.future;
        return page([
          2,
        ], next: r.url.queryParameters['ordering'] == '-created_at');
      });
      final provider = MarketplaceProvider();
      addTearDown(provider.dispose);
      final pending = provider.apply(
        MarketplaceQuery(filters: {'city': 'Old'}),
      );
      await provider.apply(MarketplaceQuery(filters: {'city': 'Multan'}));
      old.complete(
        response({
          'city': ['Bad city'],
        }, 400),
      );
      await pending;
      expect(provider.error, isNull);
      expect(provider.crops.single.id, '2');
      final more = provider.loadMore();
      await provider.apply(provider.query.copyWith(ordering: 'price'));
      oldMore.complete(page([3]));
      await more;
      expect(provider.crops.single.id, '2');
      expect(provider.isLoadingMore, isFalse);
      expect(requests.last.url.queryParameters['page'], '1');
      expect(requests.last.url.queryParameters['city'], 'Multan');
    },
  );

  testWidgets(
    'search debounces 500ms and invalidates an in-flight response immediately',
    (tester) async {
      final initial = Completer<http.Response>();
      install(
        (r) async => r.url.queryParameters['search'] == null
            ? initial.future
            : page([2]),
      );
      final provider = MarketplaceProvider();
      final pending = provider.refresh();
      await tester.pump();
      provider.search('wh');
      await tester.pump(const Duration(milliseconds: 300));
      provider.search('wheat');
      initial.complete(page([1]));
      await tester.pump();
      await pending;
      expect(provider.crops, isEmpty);
      await tester.pump(const Duration(milliseconds: 499));
      expect(requests.length, 1);
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump();
      expect(requests.length, 2);
      expect(requests.last.url.queryParameters['search'], 'wheat');
      for (var i = 0; i < 20 && provider.isLoading; i++) {
        await tester.pump();
      }
      expect(provider.error, isNull);
      expect(provider.isLoading, isFalse);
      expect(provider.crops.single.id, '2');
      provider.search('cancel');
      provider.dispose();
      await tester.pump(const Duration(seconds: 1));
      expect(requests.length, 2);
    },
  );

  test(
    'disposed provider ignores late results; dashboard and browse are isolated',
    () async {
      final late = Completer<http.Response>();
      install(
        (r) async => r.url.queryParameters['category'] == 'grains'
            ? late.future
            : page([9]),
      );
      final browse = MarketplaceProvider(
        query: MarketplaceQuery(filters: {'category': 'grains'}),
      );
      final dashboard = MarketplaceProvider();
      addTearDown(dashboard.dispose);
      final request = browse.refresh();
      browse.dispose();
      await dashboard.refresh();
      late.complete(page([1]));
      await request;
      expect(dashboard.crops.single.id, '9');
      expect(dashboard.query.filters, isEmpty);
    },
  );

  testWidgets('browse displays readable 400, retry, empty and reset states', (
    tester,
  ) async {
    var fail = true;
    install((r) async {
      if (r.url.path.endsWith('/favourites/')) return page([]);
      return fail
          ? response({
              'max_price': ['Must be greater than or equal to min_price.'],
            }, 400)
          : page([]);
    });
    await show(tester, const BuyerBrowseScreen());
    expect(
      find.textContaining('Must be greater than or equal'),
      findsOneWidget,
    );
    expect(find.textContaining('Exception:'), findsNothing);
    fail = false;
    await tester.ensureVisible(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No crops match your filters'), findsOneWidget);
    await tester.ensureVisible(find.text('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(requests.last.url.queryParameters, {
      'ordering': '-created_at',
      'page': '1',
      'page_size': '20',
    });
  });

  testWidgets(
    'filter sheet validates bounds, applies exact values, badge and removable chips',
    (tester) async {
      install((r) async => page([]));
      await show(tester, const BuyerBrowseScreen());
      await tester.tap(find.byKey(const ValueKey('marketplace-filters')));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Grains'));
      await tester.ensureVisible(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Multan'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Multan').last);
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('min_price')), '20');
      await tester.enterText(find.byKey(const ValueKey('max_price')), '10');
      await tester.ensureVisible(find.text('Apply'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(
        find.text('Maximum price must be at least the minimum price.'),
        findsOneWidget,
      );
      await tester.enterText(find.byKey(const ValueKey('max_price')), '25.50');
      await tester.ensureVisible(find.text('Next 7 days'));
      await tester.tap(find.text('Next 7 days'));
      await tester.ensureVisible(find.byTooltip('Minimum farmer rating: 4'));
      await tester.tap(find.byTooltip('Minimum farmer rating: 4'));
      await tester.ensureVisible(find.text('Apply'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      final q = requests.last.url.queryParameters;
      expect(q['city'], 'Multan');
      expect(q['category'], 'grains');
      expect(q['min_rating'], '4');
      expect(q['min_price'], '20');
      expect(q['max_price'], '25.50');
      expect(q.containsKey('in_stock'), isFalse);
      expect(
        DateTime.parse(
          q['harvest_to']!,
        ).difference(DateTime.parse(q['harvest_from']!)).inDays,
        6,
      );
      expect(find.widgetWithText(Badge, '5'), findsOneWidget);
      final cityChip = find.widgetWithText(InputChip, 'City: Multan');
      await tester.ensureVisible(cityChip);
      await tester.tap(
        find.descendant(of: cityChip, matching: find.byTooltip('Delete')),
      );
      await tester.pumpAndSettle();
      expect(requests.last.url.queryParameters.containsKey('city'), isFalse);
    },
  );

  testWidgets(
    'sort choices request only supported ordering and start at page 1',
    (tester) async {
      install((r) async => page([]));
      await show(tester, const BuyerBrowseScreen());
      for (final choice in {
        'Top Rated': '-rating',
        'Price: Low to High': 'price',
        'Price: High to Low': '-price',
        'Newest': '-created_at',
      }.entries) {
        await tester.tap(find.text('Sort'));
        await tester.pumpAndSettle();
        await tester.tap(find.text(choice.key));
        await tester.pumpAndSettle();
        expect(requests.last.url.queryParameters['ordering'], choice.value);
        expect(requests.last.url.queryParameters['page'], '1');
      }
    },
  );

  testWidgets(
    'Urdu filter sheet preserves RTL at 320px with keyboard; cancel does not apply',
    (tester) async {
      tester.view.physicalSize = const Size(320, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      MarketplaceQuery? result;
      await show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showMarketplaceFilters(
                  context,
                  MarketplaceQuery(),
                  context.read<LanguageProvider>(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
        urdu: true,
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(
        Directionality.of(tester.element(find.byType(MarketplaceFilterSheet))),
        TextDirection.rtl,
      );
      await tester.tap(find.widgetWithText(FilterChip, 'اناج'));
      tester.view.viewInsets = const FakeViewPadding(bottom: 250);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      Navigator.pop(tester.element(find.byType(MarketplaceFilterSheet)));
      await tester.pumpAndSettle();
      expect(result, isNull);
    },
  );

  testWidgets(
    'dashboard category opens scoped Browse with server filter, previews use results',
    (tester) async {
      SharedPreferences.setMockInitialValues({'buyer_language_code': 'ur'});
      install((r) async {
        if (r.url.path == '/api/session/') {
          return response({'id': 4, 'role': 'buyer'});
        }
        return page([]);
      });
      await tester.pumpWidget(const AgriConnectApp());
      await tester.pumpAndSettle();
      expect(find.byType(BuyerDashboardScreen), findsOneWidget);
      await tester.ensureVisible(find.text('سبزیاں'));
      await tester.tap(find.text('سبزیاں'));
      await tester.pumpAndSettle();
      expect(find.byType(BuyerBrowseScreen), findsOneWidget);
      final query = requests
          .lastWhere((r) => r.url.path.endsWith('/marketplace/'))
          .url
          .queryParameters;
      expect(query['category'], 'vegetables');
      expect(query['page'], '1');
      expect(find.text('فصلیں براؤز کریں'), findsOneWidget);
    },
  );

  testWidgets(
    'browse shows skeleton until first response and load-more retains first page',
    (tester) async {
      final pending = Completer<http.Response>();
      install((r) async {
        if (r.url.path.endsWith('/favourites/')) return page([]);
        return r.url.queryParameters['page'] == '1'
            ? pending.future
            : page([2]);
      });
      // Do not settle an intentionally pending loading animation.
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ChangeNotifierProvider(create: (_) => BuyerFavoriteProvider()),
          ],
          child: const MaterialApp(home: BuyerBrowseScreen()),
        ),
      );
      await tester.pump();
      expect(find.byType(MarketplaceSkeleton), findsOneWidget);
      pending.complete(page([1], count: 2, next: true));
      await tester.pumpAndSettle();
      expect(find.text('Wheat 1'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Load more'),
        350,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      expect(find.text('Wheat 1'), findsOneWidget);
      expect(find.text('Wheat 2'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
    },
  );
  testWidgets(
    'filter reset removes bounds; date picker and reversed ranges are validated',
    (tester) async {
      MarketplaceQuery? result;
      final initial = MarketplaceQuery(
        filters: {
          'city': 'Multan',
          'min_price': '30',
          'max_price': '40',
          'harvest_from': '2027-06-10',
          'harvest_to': '2027-06-01',
        },
        search: 'wheat',
      );
      await show(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async {
                result = await showMarketplaceFilters(
                  context,
                  initial,
                  context.read<LanguageProvider>(),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Apply'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(
        find.text('End date must be on or after the start date.'),
        findsOneWidget,
      );
      await tester.ensureVisible(find.text('Harvest to: 2027-06-01'));
      await tester.tap(find.text('Harvest to: 2027-06-01'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
      await tester.tap(find.text('20'));
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Apply'));
      await tester.tap(find.text('Apply'));
      await tester.pumpAndSettle();
      expect(result!.filters['harvest_to'], '2027-06-20');
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Reset'));
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(result!.filters, isEmpty);
      expect(result!.search, 'wheat');
    },
  );

  testWidgets('invalid price precision is rejected locally before Apply', (
    tester,
  ) async {
    await show(
      tester,
      Scaffold(
        body: MarketplaceFilterSheet(
          query: MarketplaceQuery(),
          lang: LanguageProvider(),
        ),
      ),
    );
    await tester.enterText(find.byKey(const ValueKey('min_price')), '2.001');
    await tester.ensureVisible(find.text('Apply'));
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter 0 to 99999999.99 with up to two decimal places.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'dashboard search queries server with debounce and see-more carries search to Browse',
    (tester) async {
      install((r) async {
        if (r.url.path == '/api/session/') {
          return response({'id': 4, 'role': 'buyer'});
        }
        return page([]);
      });
      await tester.pumpWidget(const AgriConnectApp());
      await tester.pumpAndSettle();
      final before = requests
          .where((r) => r.url.path.endsWith('/marketplace/'))
          .length;
      await tester.enterText(find.byType(TextField), 'wheat');
      await tester.pump(const Duration(milliseconds: 499));
      expect(
        requests.where((r) => r.url.path.endsWith('/marketplace/')).length,
        before,
      );
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pumpAndSettle();
      expect(requests.last.url.queryParameters['search'], 'wheat');
      await tester.ensureVisible(find.text('See More'));
      await tester.tap(find.text('See More'));
      await tester.pumpAndSettle();
      expect(find.byType(BuyerBrowseScreen), findsOneWidget);
      expect(
        requests
            .lastWhere((r) => r.url.path.endsWith('/marketplace/'))
            .url
            .queryParameters['search'],
        'wheat',
      );
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'wheat',
      );
    },
  );
}
