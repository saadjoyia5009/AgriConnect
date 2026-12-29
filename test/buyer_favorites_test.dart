import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/models/crop_model.dart';
import 'package:agriconnect/app.dart';
import 'package:agriconnect/config/app_theme.dart';
import 'package:agriconnect/screens/buyer/buyer_dashboard_screen.dart';
import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/buyer_favorite_provider.dart';
import 'package:agriconnect/providers/crop_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/buyer/buyer_crop_detail_screen.dart';
import 'package:agriconnect/screens/buyer/buyer_favorites_screen.dart';
import 'package:agriconnect/screens/buyer/buyer_browse_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/widgets/buyer/buyer_favorite_crop_card.dart';
import 'package:agriconnect/widgets/buyer/buyer_favorites_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const endpoint = '/api/crops/favourites/';
// FavouriteCropSerializer embeds CropSerializer. Bookmark and crop IDs differ.
Map<String, dynamic> favorite(int id, {String status = 'active'}) => {
  'id': id + 1000,
  'created_at': '2027-01-01T12:00:00Z',
  'crop': {
    'id': id,
    'name': 'Crop $id',
    'category': 'grains',
    'quantity': status == 'active' ? '10.00' : '0.00',
    'price_per_unit': '50.00',
    'unit': 'kg',
    'status': status,
    'image': '',
    'image_url': '',
  },
};

http.Response reply(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);
http.Response page(
  List<Map<String, dynamic>> rows, {
  int? count,
  String? next,
}) => reply({
  'count': count ?? rows.length,
  'next': next,
  'previous': null,
  'results': rows,
});
CropModel crop(int id, {String status = 'active'}) =>
    CropModel.fromJson(favorite(id, status: status)['crop']);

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
      MockClient((request) async {
        requests.add(request);
        return handle(request);
      }),
    );
  }

  test(
    'loads all 50-row pages using crop IDs, retains sold-out and filters categories',
    () async {
      install((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, endpoint);
        expect(request.headers['authorization'], 'Bearer test-access');
        expect(request.url.host, isNot('other-host'));
        return request.url.queryParameters['page'] == '1'
            ? page(
                List.generate(50, (i) => favorite(i + 1)),
                count: 51,
                next: 'https://other-host/api/crops/favourites/?page=2',
              )
            : page([favorite(51, status: 'sold_out')], count: 51);
      });
      final provider = BuyerFavoriteProvider();
      await provider.fetchFavorites();
      expect(provider.allFavorites, hasLength(51));
      expect(provider.isFavorite('51'), isTrue);
      expect(provider.isFavorite('1051'), isFalse);
      expect(provider.allFavorites.last.status, 'sold_out');
      provider.changeCategory('Grains');
      expect(provider.favoriteCrops, hasLength(51));
      expect(provider.errorMessage, isNull);
      expect(requests, hasLength(2));
      provider.dispose();
    },
  );

  test(
    'add, restart, draft visibility and delete follow persistent API state',
    () async {
      final saved = <Map<String, dynamic>>[];
      install((request) async {
        switch (request.method) {
          case 'POST':
            expect(jsonDecode(request.body), {'crop_id': 9});
            saved.add(favorite(9));
            return reply(saved.single, 201);
          case 'DELETE':
            expect(request.url.path, '${endpoint}9/');
            saved.clear();
            return http.Response('', 204);
          default:
            return page(
              saved.where((row) => row['crop']['status'] != 'draft').toList(),
            );
        }
      });
      var provider = BuyerFavoriteProvider();
      expect(await provider.toggleFavorite(crop(9)), isTrue);
      provider.dispose();
      provider = BuyerFavoriteProvider();
      await provider.fetchFavorites();
      expect(provider.isFavorite('9'), isTrue);
      saved.single['crop']['status'] = 'draft';
      await provider.fetchFavorites();
      expect(provider.allFavorites, isEmpty);
      expect(saved, hasLength(1));
      saved.single['crop']['status'] = 'sold_out';
      await provider.fetchFavorites();
      expect(provider.canToggle(crop(9, status: 'sold_out')), isTrue);
      expect(await provider.removeFavorite('9'), isTrue);
      expect(saved, isEmpty);
      expect(provider.allFavorites, isEmpty);
      expect(provider.canToggle(crop(9, status: 'sold_out')), isFalse);
      provider.dispose();
    },
  );

  test(
    'failed add/remove and malformed success preserve confirmed state',
    () async {
      var response = page([]);
      install((_) async => response);
      final provider = BuyerFavoriteProvider();
      await provider.fetchFavorites();
      for (final failure in [
        reply({'detail': 'Not found'}, 404),
        reply({'detail': 'Unavailable'}, 500),
        reply({}),
        reply(favorite(99)),
      ]) {
        response = failure;
        expect(await provider.toggleFavorite(crop(2)), isFalse);
        expect(provider.allFavorites, isEmpty);
        expect(provider.isSubmitting, isFalse);
        expect(provider.errorMessage, isNotNull);
      }
      response = reply(favorite(2), 200); // Idempotent POST.
      expect(await provider.toggleFavorite(crop(2)), isTrue);
      response = reply({'detail': 'Cannot remove'}, 500);
      expect(await provider.removeFavorite('2'), isFalse);
      expect(provider.isFavorite('2'), isTrue);
      provider.dispose();
    },
  );

  test('duplicate taps and overlapping fetches issue one operation', () async {
    final loading = Completer<http.Response>();
    final adding = Completer<http.Response>();
    install(
      (request) => request.method == 'GET' ? loading.future : adding.future,
    );
    final provider = BuyerFavoriteProvider();
    final first = provider.fetchFavorites();
    final second = provider.fetchFavorites();
    loading.complete(page([]));
    await Future.wait([first, second]);
    expect(requests, hasLength(1));
    final add = provider.toggleFavorite(crop(3));
    expect(await provider.toggleFavorite(crop(3)), isFalse);
    await provider.fetchFavorites();
    adding.complete(reply(favorite(3), 201));
    expect(await add, isTrue);
    expect(requests, hasLength(2));
    expect(provider.allFavorites, hasLength(1));
    provider.dispose();
  });

  test(
    'second-page failure does not publish a partial inbox, retry replaces it',
    () async {
      var failing = false;
      install((request) async {
        if (!failing) return page([favorite(6)]);
        return request.url.queryParameters['page'] == '1'
            ? page([favorite(7)], count: 2, next: '$endpoint?page=2')
            : reply({'detail': 'Unavailable'}, 503);
      });
      final provider = BuyerFavoriteProvider();
      await provider.fetchFavorites();
      failing = true;
      await provider.fetchFavorites();
      expect(provider.allFavorites.single.id, '6');
      expect(provider.loadError, isNotNull);
      failing = false;
      await provider.fetchFavorites();
      expect(provider.loadError, isNull);
      provider.dispose();
    },
  );

  for (final operation in ['GET', 'POST']) {
    test(
      'account change discards a delayed $operation result and clears favourites',
      () async {
        var userId = 1;
        final delayed = Completer<http.Response>();
        var delay = false;
        install((request) async {
          if (request.url.path == '/api/session/') {
            return reply({'id': userId, 'role': 'buyer'});
          }
          if (delay) return delayed.future;
          return page([favorite(1)]);
        });
        final auth = AuthProvider();
        await auth.restoreSession();
        final provider = BuyerFavoriteProvider(auth: auth);
        await provider.fetchFavorites();
        delay = true;
        final pending = operation == 'GET'
            ? provider.fetchFavorites()
            : provider.toggleFavorite(crop(2));
        userId = 2;
        await auth.restoreSession();
        expect(provider.allFavorites, isEmpty);
        delayed.complete(
          operation == 'GET' ? page([favorite(2)]) : reply(favorite(2), 201),
        );
        await pending;
        expect(provider.allFavorites, isEmpty);
        expect(provider.hasLoaded, isFalse);
        delay = false;
        await provider.fetchFavorites();
        await ApiService.client.expireSession();
        expect(provider.allFavorites, isEmpty);
        final count = requests.length;
        await provider.fetchFavorites();
        expect(requests, hasLength(count));
        provider.dispose();
        auth.dispose();
      },
    );
  }

  Future<void> show(
    WidgetTester tester,
    BuyerFavoriteProvider favorites,
    Widget screen,
  ) async {
    tester.view.physicalSize = const Size(800, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: favorites),
          ChangeNotifierProvider(create: (_) => CropProvider()),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ],
        child: MaterialApp(theme: AppTheme.lightTheme, home: screen),
      ),
    );
  }

  testWidgets(
    'dashboard and saved list restore the same favourites after app restart',
    (tester) async {
      final saved = [favorite(11, status: 'sold_out')];
      install((request) async {
        switch (request.url.path) {
          case '/api/session/':
            return reply({'id': 4, 'role': 'buyer'});
          case '/api/crops/marketplace/':
            return page([Map<String, dynamic>.from(favorite(3)['crop'])]);
          case endpoint:
            if (request.method == 'POST') {
              expect(jsonDecode(request.body), {'crop_id': 3});
              saved.add(favorite(3));
              return reply(saved.last, 201);
            }
            return page(saved);
          default:
            fail('Unexpected request ${request.url.path}');
        }
      });
      for (var launch = 0; launch < 2; launch++) {
        await tester.pumpWidget(const AgriConnectApp());
        await tester.pumpAndSettle();
        final provider = tester
            .element(find.byType(BuyerDashboardScreen))
            .read<BuyerFavoriteProvider>();
        if (launch == 0) {
          final heart = find.byIcon(Icons.favorite_border_rounded);
          await tester.ensureVisible(heart);
          await tester.pumpAndSettle();
          await tester.tap(heart);
          await tester.pumpAndSettle();
        }
        expect(provider.allFavorites, hasLength(2));
        expect(provider.isFavorite('11'), isTrue);
        expect(provider.isFavorite('3'), isTrue);
        final viewAll = find.descendant(
          of: find.byType(BuyerFavoritesPreview),
          matching: find.text('View All'),
        );
        await tester.ensureVisible(viewAll);
        await tester.pumpAndSettle();
        await tester.tap(viewAll);
        await tester.pumpAndSettle();
        expect(find.byType(BuyerFavoritesScreen), findsOneWidget);
        expect(find.byType(BuyerFavoriteCropCard), findsNWidgets(2));
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      }
    },
  );

  testWidgets('browse heart saves through the API and updates shared state', (
    tester,
  ) async {
    install((request) async {
      if (request.url.path == '/api/crops/marketplace/') {
        return page([Map<String, dynamic>.from(favorite(3)['crop'])]);
      }
      expect(request.url.path, endpoint);
      if (request.method == 'POST') {
        expect(jsonDecode(request.body), {'crop_id': 3});
        return reply(favorite(3), 201);
      }
      return page([]);
    });
    final provider = BuyerFavoriteProvider();
    await show(tester, provider, const BuyerBrowseScreen());
    await tester.pumpAndSettle();
    final heart = find.byIcon(Icons.favorite_border_rounded);
    await tester.ensureVisible(heart);
    await tester.pumpAndSettle();
    await tester.tap(heart);
    await tester.pumpAndSettle();
    expect(provider.isFavorite('3'), isTrue);
    expect(find.byIcon(Icons.favorite_border_rounded), findsNothing);
    expect(requests.where((request) => request.method == 'POST'), hasLength(1));
    await tester.pumpWidget(const SizedBox());
    provider.dispose();
  });

  testWidgets('both detail hearts reflect confirmed add/remove and failure', (
    tester,
  ) async {
    var fail = true;
    install((request) async {
      if (request.method == 'GET') return page([]);
      if (fail) return reply({'detail': 'Unavailable'}, 503);
      return request.method == 'POST'
          ? reply(favorite(3), 201)
          : http.Response('', 204);
    });
    final provider = BuyerFavoriteProvider();
    await show(tester, provider, BuyerCropDetailScreen(crop: crop(3)));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pumpAndSettle();
    expect(
      find.text('Unable to update favourites. Please try again.'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    fail = false;
    await tester.tap(find.byIcon(Icons.favorite_border_rounded));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsOneWidget);
    await tester.tap(find.byIcon(Icons.favorite));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite_border_rounded), findsOneWidget);
    expect(find.byIcon(Icons.favorite_border), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    provider.dispose();
  });

  testWidgets(
    'saved screen handles loading, retry, sold-out removal and empty refresh',
    (tester) async {
      final loading = Completer<http.Response>();
      var response = loading.future;
      install(
        (request) async =>
            request.method == 'DELETE' ? http.Response('', 204) : response,
      );
      final provider = BuyerFavoriteProvider();
      await show(tester, provider, const BuyerFavoritesScreen());
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      loading.complete(reply({'detail': 'Offline'}, 503));
      await tester.pumpAndSettle();
      expect(find.text('No favorite crops found'), findsNothing);
      response = Future.value(page([favorite(11, status: 'sold_out')]));
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.byType(BuyerFavoriteCropCard), findsOneWidget);
      expect(find.text('Sold Out'), findsOneWidget);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      await tester.tap(find.byIcon(Icons.favorite));
      await tester.pumpAndSettle();
      expect(find.byType(BuyerFavoriteCropCard), findsNothing);
      response = Future.value(page([favorite(12)]));
      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 420));
      await tester.pumpAndSettle();
      expect(find.text('Crop 12'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      provider.dispose();
    },
  );

  testWidgets(
    'dashboard preview uses saved crops even when marketplace excludes them',
    (tester) async {
      install((_) async => page([favorite(11, status: 'sold_out')]));
      final provider = BuyerFavoriteProvider();
      await provider.fetchFavorites();
      provider.changeCategory('Vegetables');
      await show(
        tester,
        provider,
        const Scaffold(body: BuyerFavoritesPreview()),
      );
      await tester.pumpAndSettle();
      expect(provider.favoriteCrops, isEmpty);
      expect(find.byType(Image), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      provider.dispose();
    },
  );
}
