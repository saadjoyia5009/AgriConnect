import 'dart:async';
import 'dart:convert';
import 'package:agriconnect/app.dart';
import 'package:agriconnect/l10n/app_localizations.dart';
import 'package:agriconnect/models/crop_model.dart';
import 'package:agriconnect/models/farmer_public_profile.dart';
import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/buyer_favorite_provider.dart';
import 'package:agriconnect/providers/farmer_public_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/buyer/buyer_crop_detail_screen.dart';
import 'package:agriconnect/screens/farmers/farmer_public_profile_screen.dart';
import 'package:agriconnect/screens/reviews/farmer_reviews_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> publicProfile({
  String? location = 'Multan',
  double? rating = 4.5,
}) => {
  'id': 8,
  'display_name': 'Ayesha Khan',
  'profile_photo_url': null,
  'location': location,
  'member_since': '2020-01-02T00:00:00Z',
  'avg_rating': rating,
  'rating_count': rating == null ? 0 : 21,
  'active_listings_count': 22,
  'completed_orders_count': 37,
};
Map<String, dynamic> crop(int id) => {
  'id': id,
  'farmer': 8,
  'farmer_name': 'Ayesha Khan',
  'name': 'Wheat $id',
  'quantity': '5',
  'unit': 'kg',
  'price_per_unit': '40',
  'farm_location': 'Multan',
  'category': 'grains',
  'status': 'active',
  'avg_rating': 4.5,
  'rating_count': 21,
};
Map<String, dynamic> review(int id) => {
  'id': id,
  'order': id + 100,
  'buyer': 9,
  'farmer': 8,
  'rating': 5,
  'comment': 'Fresh produce $id',
  'farmer_reply': 'Thank you',
  'is_hidden': false,
  'created_at': '2027-01-01T00:00:00Z',
  'updated_at': '2027-01-01T00:00:00Z',
};
Map<String, dynamic> page(
  List<Map<String, dynamic>> rows, {
  bool more = false,
}) => {
  'results': rows,
  'count': more ? 22 : rows.length,
  'next': more ? 'https://untrusted.invalid/api/farmers/8/crops/?page=2' : null,
  'previous': null,
  'avg_rating': 4.5,
  'rating_count': 21,
};
http.Response reply(Object body, [int status = 200]) =>
    http.Response(jsonEncode(body), status);

class BuyerAuth extends AuthProvider {
  @override
  String get role => 'buyer';
  @override
  int get userId => 9;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;
  late List<http.Request> requests;
  setUp(() {
    original = ApiService.client;
    requests = [];
    FlutterSecureStorage.setMockInitialValues({'access_token': 'test-access'});
    SharedPreferences.setMockInitialValues({});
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
        expectSync(request.url.host, isNot('untrusted.invalid'));
        return handle(request);
      }),
    );
  }

  Future<http.Response> normal(http.Request r) async {
    switch (r.url.path) {
      case '/api/session/':
        return reply({'id': 9, 'role': 'buyer'});
      case '/api/farmers/8/':
        return reply(publicProfile());
      case '/api/farmers/8/crops/':
        return reply(page([crop(3)]));
      case '/api/farmers/8/reviews/':
        return reply(page([review(1)]));
      case '/api/crops/marketplace/':
        return reply(page([crop(3)]));
      case '/api/crops/favourites/':
        return reply(page([]));
      default:
        throw StateError('Unexpected test request ${r.url.path}');
    }
  }

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    String locale = 'en',
    double width = 480,
  }) async {
    tester.view.physicalSize = Size(width, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<LanguageProvider>(
            create: (_) => LanguageProvider(initialLocale: Locale(locale)),
          ),
          ChangeNotifierProvider<AuthProvider>(create: (_) => BuyerAuth()),
          ChangeNotifierProvider(create: (_) => BuyerFavoriteProvider()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: child,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Widget launcher() => Builder(
    builder: (context) => Scaffold(
      body: TextButton(
        onPressed: () => openFarmerPublicProfile(context, 8),
        child: const Text('Open'),
      ),
    ),
  );
  Future<void> open(WidgetTester tester) async {
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  test('public model reads exact fields and nullable metadata', () {
    final profile = FarmerPublicProfile.fromJson(
      publicProfile(location: null, rating: null),
    );
    expect(profile.id, 8);
    expect(profile.location, isNull);
    expect(profile.photoUrl, isNull);
    expect(profile.memberSince.year, 2020);
    expect(profile.ratingSummary.average, isNull);
    expect(profile.activeListingsCount, 22);
    expect(profile.completedOrdersCount, 37);
  });

  test(
    'uses user ID, independent authenticated endpoints and contract pagination',
    () async {
      install(normal);
      final provider = FarmerPublicProvider(8);
      addTearDown(provider.dispose);
      await provider.refresh();
      expect(provider.profile!.displayName, 'Ayesha Khan');
      expect(provider.crops.single.id, '3');
      expect(provider.reviews.reviews.single.id, 1);
      expect(requests.map((r) => r.url.path).toSet(), {
        '/api/farmers/8/',
        '/api/farmers/8/crops/',
        '/api/farmers/8/reviews/',
      });
      for (final r in requests.where((r) => r.url.path != '/api/farmers/8/')) {
        expect(r.url.queryParameters, {'page': '1', 'page_size': '20'});
      }
    },
  );

  test(
    'unavailable profile never requests crops/reviews; no private endpoint fallback',
    () async {
      install((r) async => reply({'detail': 'Not found.'}, 404));
      final provider = FarmerPublicProvider(8);
      addTearDown(provider.dispose);
      await provider.refresh();
      expect(provider.profile, isNull);
      expect(provider.error, isA<ApiException>());
      expect(requests.length, 1);
      expect(provider.crops, isEmpty);
    },
  );

  test(
    'crop pagination guards duplicates, retries page 2 and preserves existing rows',
    () async {
      final release = Completer<void>();
      var attempts = 0;
      install((r) async {
        if (r.url.path.endsWith('/crops/')) {
          if (r.url.queryParameters['page'] == '1') {
            return reply(page([crop(3)], more: true));
          }
          attempts++;
          if (attempts == 1) {
            await release.future;
            return reply({'detail': 'Unavailable'}, 503);
          }
          return reply(page([crop(3), crop(4)]));
        }
        return normal(r);
      });
      final provider = FarmerPublicProvider(8);
      addTearDown(provider.dispose);
      await provider.refresh();
      final loading = provider.loadCrops(more: true);
      await provider.loadCrops(more: true);
      release.complete();
      await loading;
      expect(attempts, 1);
      expect(provider.crops.single.id, '3');
      expect(provider.cropsError, isNotNull);
      await provider.loadCrops(more: true);
      expect(provider.crops.map((c) => c.id), ['3', '4']);
      expect(provider.hasMoreCrops, isFalse);
      expect(attempts, 2);
    },
  );

  test(
    'section failure does not hide profile or other section; reload starts at page 1',
    () async {
      var fail = true;
      install((r) async {
        if (r.url.path.endsWith('/reviews/') && fail) {
          throw http.ClientException('offline');
        }
        return normal(r);
      });
      final provider = FarmerPublicProvider(8);
      addTearDown(provider.dispose);
      await provider.refresh();
      expect(provider.error, isNull);
      expect(provider.crops, hasLength(1));
      expect(provider.reviews.error, isNotNull);
      fail = false;
      await provider.refresh();
      expect(provider.reviews.error, isNull);
      expect(provider.reviews.reviews, hasLength(1));
      expect(requests.last.url.queryParameters['page'], '1');
    },
  );

  test(
    'late completion after disposal cannot expose data or start child requests',
    () async {
      final response = Completer<http.Response>();
      install((r) => response.future);
      final provider = FarmerPublicProvider(8);
      final pending = provider.refresh();
      provider.dispose();
      response.complete(reply(publicProfile()));
      await pending;
      expect(requests.length, 1);
      expect(provider.profile, isNull);
    },
  );

  testWidgets(
    'crop farmer card opens profile, real stats and crops; crop drilldown returns',
    (tester) async {
      install(normal);
      await show(
        tester,
        BuyerCropDetailScreen(crop: CropModel.fromJson(crop(3))),
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('open-public-farmer')),
      );
      expect(find.byType(FarmerPublicProfileScreen), findsOneWidget);
      expect(find.text('Ayesha Khan'), findsOneWidget);
      expect(find.text('Completed orders: 37'), findsOneWidget);
      expect(find.text('Active Listings: 22'), findsOneWidget);
      expect(find.textContaining('2020'), findsOneWidget);
      await tapVisible(tester, find.byKey(const ValueKey('farmer-crop-3')));
      expect(find.byType(BuyerCropDetailScreen), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(FarmerPublicProfileScreen), findsOneWidget);
      expect(requests.where((r) => r.url.path == '/api/farmers/8/').length, 2);
    },
  );

  testWidgets(
    'reviews render replies, paginate and retain first page during retry',
    (tester) async {
      var fail = true;
      install((r) async {
        if (r.url.path.endsWith('/reviews/')) {
          if (r.url.queryParameters['page'] == '1') {
            return reply(page([review(1)], more: true));
          }
          if (fail) return reply({'detail': 'Unavailable'}, 503);
          return reply(page([review(2)]));
        }
        return normal(r);
      });
      await show(tester, launcher());
      await open(tester);
      await tapVisible(
        tester,
        find.byKey(const ValueKey('public-farmer-reviews')),
      );
      expect(find.text('Fresh produce 1'), findsOneWidget);
      expect(find.text('Thank you'), findsOneWidget);
      await tapVisible(tester, find.text('Load more'));
      expect(find.text('Fresh produce 1'), findsOneWidget);
      fail = false;
      await tapVisible(tester, find.text('Retry'));
      expect(find.text('Fresh produce 2'), findsOneWidget);
      expect(
        requests
            .where((r) => r.url.path.endsWith('/reviews/'))
            .last
            .url
            .queryParameters['page'],
        '2',
      );
    },
  );

  testWidgets(
    '404 is readable and retry restores profile; missing location never uses crop address',
    (tester) async {
      var fail = true;
      install((r) async {
        if (r.url.path == '/api/farmers/8/') {
          return fail
              ? reply({'detail': 'Not found.'}, 404)
              : reply(publicProfile(location: null));
        }
        return normal(r);
      });
      await show(tester, launcher());
      await open(tester);
      expect(find.text('This farmer profile is unavailable.'), findsOneWidget);
      expect(find.byKey(const ValueKey('public-farmer-crops')), findsNothing);
      fail = false;
      await tapVisible(tester, find.text('Retry'));
      expect(find.text('Location not shared'), findsOneWidget);
      expect(find.textContaining('Exception:'), findsNothing);
    },
  );

  testWidgets('empty crops and reviews are distinct successful states', (
    tester,
  ) async {
    install((r) async {
      if (r.url.path == '/api/farmers/8/') {
        return reply({
          ...publicProfile(rating: null),
          'active_listings_count': 0,
        });
      }
      return reply({...page([]), 'avg_rating': null, 'rating_count': 0});
    });
    await show(tester, launcher());
    await open(tester);
    expect(find.text('No active crops available.'), findsOneWidget);
    await tapVisible(
      tester,
      find.byKey(const ValueKey('public-farmer-reviews')),
    );
    expect(find.text('No reviews yet'), findsNWidgets(2));
  });

  testWidgets(
    'Urdu survives crop/profile/reviews navigation on narrow display',
    (tester) async {
      install(normal);
      await show(
        tester,
        BuyerCropDetailScreen(crop: CropModel.fromJson(crop(3))),
        locale: 'ur',
        width: 320,
      );
      await tapVisible(
        tester,
        find.byKey(const ValueKey('open-public-farmer')),
      );
      expect(find.text('کسان کا پروفائل'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('کسان کا پروفائل'))),
        TextDirection.rtl,
      );
      expect(tester.takeException(), isNull);
      await tapVisible(tester, find.text('کسان کی درجہ بندی'));
      expect(find.byType(FarmerReviewsScreen), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(FarmerReviewsScreen))),
        TextDirection.rtl,
      );
    },
  );

  testWidgets(
    'invalid farmer ID cannot navigate or fetch an invented profile',
    (tester) async {
      install(normal);
      await show(
        tester,
        BuyerCropDetailScreen(
          crop: CropModel.fromJson({...crop(3), 'farmer': null}),
        ),
      );
      final tile = tester.widget<InkWell>(
        find.byKey(const ValueKey('open-public-farmer')),
      );
      expect(tile.onTap, isNull);
      expect(requests.any((r) => r.url.path.contains('/farmers/')), isFalse);
    },
  );

  testWidgets(
    'buyer-scoped Urdu survives dashboard to detail to public profile',
    (tester) async {
      SharedPreferences.setMockInitialValues({'buyer_language_code': 'ur'});
      install(normal);
      tester.view.physicalSize = const Size(800, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(const AgriConnectApp());
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('Wheat 3'));
      await tapVisible(
        tester,
        find.byKey(const ValueKey('open-public-farmer')),
      );
      expect(find.text('کسان کا پروفائل'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.text('کسان کا پروفائل'))),
        TextDirection.rtl,
      );
    },
  );
  testWidgets(
    'initial loading and crop failure show progress/retry, not a false empty state',
    (tester) async {
      final pending = Completer<http.Response>();
      var fail = true;
      install((r) async {
        if (r.url.path == '/api/farmers/8/') return pending.future;
        if (r.url.path.endsWith('/crops/') && fail) {
          return reply({'detail': 'Unavailable'}, 503);
        }
        return normal(r);
      });
      await show(tester, launcher());
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      pending.complete(reply(publicProfile()));
      await tester.pumpAndSettle();
      expect(find.text('Ayesha Khan'), findsOneWidget);
      expect(find.text('No active crops available.'), findsNothing);
      fail = false;
      await tapVisible(tester, find.text('Retry'));
      expect(find.byKey(const ValueKey('farmer-crop-3')), findsOneWidget);
    },
  );

  testWidgets('crop load-more UI appends results and does not reload profile', (
    tester,
  ) async {
    install((r) async {
      if (r.url.path.endsWith('/crops/')) {
        return r.url.queryParameters['page'] == '1'
            ? reply(page([crop(3)], more: true))
            : reply(page([crop(4)]));
      }
      return normal(r);
    });
    await show(tester, launcher());
    await open(tester);
    await tapVisible(tester, find.text('Load more crops'));
    expect(find.byKey(const ValueKey('farmer-crop-3')), findsOneWidget);
    expect(find.byKey(const ValueKey('farmer-crop-4')), findsOneWidget);
    expect(find.text('Load more crops'), findsNothing);
    expect(requests.where((r) => r.url.path == '/api/farmers/8/').length, 1);
  });

  test(
    'a later unavailable profile hides old content and does not reload reviews',
    () async {
      var unavailable = false;
      install((r) async {
        if (unavailable && r.url.path == '/api/farmers/8/') {
          return reply({'detail': 'Not found.'}, 404);
        }
        return normal(r);
      });
      final state = FarmerPublicProvider(8);
      addTearDown(state.dispose);
      await state.refresh();
      expect(state.profile, isNotNull);
      final calls = requests.length;
      unavailable = true;
      await state.refresh();
      expect(state.profile, isNull);
      expect(state.crops, isEmpty);
      expect(requests.length, calls + 1);
    },
  );
}
