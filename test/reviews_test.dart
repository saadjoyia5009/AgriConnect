import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/l10n/app_localizations.dart';
import 'package:agriconnect/models/crop_model.dart';
import 'package:agriconnect/models/review_model.dart';
import 'package:agriconnect/models/user_profile_model.dart';
import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/buyer_favorite_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/providers/order_provider.dart';
import 'package:agriconnect/providers/profile_provider.dart';
import 'package:agriconnect/providers/review_provider.dart';
import 'package:agriconnect/providers/theme_provider.dart';
import 'package:agriconnect/screens/buyer/buyer_crop_detail_screen.dart';
import 'package:agriconnect/screens/farmer/farmer_profile_screen.dart';
import 'package:agriconnect/screens/orders/order_detail_screen.dart';
import 'package:agriconnect/screens/reviews/farmer_reviews_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/review_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/widgets/reviews/order_review_section.dart';
import 'package:agriconnect/widgets/reviews/review_editor_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> reviewJson({
  int id = 1,
  bool hidden = false,
  String comment = 'Fresh produce',
  String reply = '',
}) => {
  'id': id,
  'order': 7,
  'buyer': 9,
  'farmer': 8,
  'rating': 5,
  'comment': comment,
  'farmer_reply': reply,
  'is_hidden': hidden,
  'created_at': '2027-01-01T12:00:00Z',
  'updated_at': '2027-01-01T12:00:00Z',
};
http.Response jsonResponse(Object value, [int status = 200]) =>
    http.Response(jsonEncode(value), status);
Map<String, dynamic> reviewPage(
  List<Map<String, dynamic>> rows, {
  String? next,
}) => {
  'count': 21,
  'next': next,
  'previous': null,
  'results': rows,
  'avg_rating': 3.5,
  'rating_count': 21,
};

class TestAuth extends AuthProvider {
  TestAuth(this.testRole);
  final String testRole;
  @override
  String get role => testRole;
  @override
  int get userId => testRole == 'farmer' ? 8 : 9;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;
  setUp(() {
    original = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({'access_token': 'test-access'});
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() {
    ApiService.client.close();
    ApiService.client = original;
  });
  void mock(Future<http.Response> Function(http.Request) handler) {
    ApiService.client = SessionClient(
      MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer test-access');
        return handler(request);
      }),
    );
  }

  Future<void> show(
    WidgetTester tester,
    Widget child, {
    String role = 'buyer',
    String locale = 'en',
  }) async {
    tester.view.physicalSize = const Size(480, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(create: (_) => TestAuth(role)),
          ChangeNotifierProvider(
            create: (_) => LanguageProvider(initialLocale: Locale(locale)),
          ),
          ChangeNotifierProvider(create: (_) => OrderProvider()),
          ChangeNotifierProvider(create: (_) => ProfileProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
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

  Widget section() => const Scaffold(
    body: SingleChildScrollView(child: OrderReviewSection(orderId: '7')),
  );

  test('models parse server summaries and keep them out of crop writes', () {
    final crop = CropModel.fromJson({
      'id': 1,
      'avg_rating': 4.25,
      'rating_count': 12,
    });
    expect(crop.avgRating, 4.25);
    expect(crop.copyWith(name: 'Edited').ratingCount, 12);
    expect(crop.toJson().containsKey('avg_rating'), isFalse);
    final profile = UserProfileModel.fromJson({
      'data': {'avg_rating': null, 'rating_count': 0},
    });
    expect(profile.avgRating, isNull);
    expect(profile.ratingCount, 0);
    final review = ReviewModel.fromJson(reviewJson(hidden: true));
    expect(review.isHidden, isTrue);
    expect(review.createdAt.isUtc, isTrue);
    expect(
      () => ReviewModel.fromJson({...reviewJson(), 'rating': 6}),
      throwsFormatException,
    );
  });

  testWidgets(
    'completed order creates one review, validates, and restores it on reopen',
    (tester) async {
      Map<String, dynamic>? saved;
      final pending = Completer<void>();
      var posts = 0;
      mock((request) async {
        if (request.url.path == '/api/orders/7/') {
          return jsonResponse({
            'id': 7,
            'status': 'completed',
            'crop_name': 'Wheat',
          });
        }
        expect(request.url.path, '/api/orders/7/review/');
        if (request.method == 'GET') {
          return saved == null ? jsonResponse({}, 404) : jsonResponse(saved!);
        }
        posts++;
        expect(jsonDecode(request.body), {
          'rating': 5,
          'comment': 'Great produce',
        });
        await pending.future;
        saved = reviewJson(comment: 'Great produce');
        return jsonResponse(saved!, 201);
      });
      await show(tester, const OrderDetailScreen(orderId: '7'));
      await tester.ensureVisible(find.text('Rate Farmer'));
      await tester.tap(find.text('Rate Farmer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Please select a rating from 1 to 5 stars.'),
        findsOneWidget,
      );
      expect(posts, 0);
      await tester.tap(find.byKey(const ValueKey('review-star-5')));
      await tester.enterText(find.byType(TextField), 'Great produce');
      await tester.tap(find.text('Save'));
      await tester.tap(find.text('Save'));
      await tester.pump();
      expect(posts, 1);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      pending.complete();
      await tester.pumpAndSettle();
      expect(find.byType(ReviewEditorSheet), findsNothing);
      expect(find.text('Great produce'), findsOneWidget);
      expect(find.text('Rate Farmer'), findsNothing);
      expect(find.text('Review saved.'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await show(tester, section());
      expect(find.text('Great produce'), findsOneWidget);
      expect(find.text('Rate Farmer'), findsNothing);
      expect(posts, 1);
    },
  );

  testWidgets('non-completed orders never offer rating or request a review', (
    tester,
  ) async {
    var calls = 0;
    mock((request) async {
      calls++;
      expect(request.url.path, '/api/orders/7/');
      return jsonResponse({'id': 7, 'status': 'delivered'});
    });
    await show(tester, const OrderDetailScreen(orderId: '7'));
    expect(find.text('Rate Farmer'), findsNothing);
    expect(find.byType(OrderReviewSection), findsNothing);
    expect(calls, 1);
  });

  testWidgets(
    'load failures are not treated as missing reviews; retry recovers',
    (tester) async {
      var loads = 0;
      mock(
        (_) async =>
            ++loads == 1 ? jsonResponse({}, 503) : jsonResponse({}, 404),
      );
      await show(tester, section());
      expect(find.text('Rate Farmer'), findsNothing);
      expect(
        find.text(
          'Unable to complete the review request. Check your connection and try again.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Rate Farmer'), findsOneWidget);
    },
  );

  testWidgets(
    'buyer edits a hidden review with only changed buyer-writable fields',
    (tester) async {
      var saved = reviewJson(hidden: true);
      var patches = 0;
      mock((request) async {
        if (request.method == 'GET') return jsonResponse(saved);
        expect(request.method, 'PATCH');
        expect(request.url.path, '/api/reviews/1/');
        expect(jsonDecode(request.body), {'comment': 'Updated comment'});
        patches++;
        saved = reviewJson(hidden: true, comment: 'Updated comment');
        return jsonResponse(saved);
      });
      await show(tester, section());
      expect(
        find.text('Hidden from public reviews by moderation.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Edit Review'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Updated comment');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(patches, 1);
      expect(find.text('Updated comment'), findsOneWidget);
      expect(
        find.text('Hidden from public reviews by moderation.'),
        findsOneWidget,
      );
      expect(find.text('Rate Farmer'), findsNothing);
    },
  );

  for (final status in [400, 403]) {
    testWidgets('$status preserves the form and shows readable backend errors', (
      tester,
    ) async {
      mock(
        (request) async => request.method == 'GET'
            ? jsonResponse({}, 404)
            : jsonResponse(
                status == 400
                    ? {
                        'comment': [
                          'Ensure this field has no more than 500 characters.',
                        ],
                      }
                    : {
                        'detail':
                            'An active, verified buyer account is required.',
                      },
                status,
              ),
      );
      await show(tester, section());
      await tester.tap(find.text('Rate Farmer'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('review-star-4')));
      await tester.enterText(find.byType(TextField), 'Preserve this comment');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.byType(ReviewEditorSheet), findsOneWidget);
      expect(find.text('Preserve this comment'), findsOneWidget);
      expect(
        find.textContaining(
          status == 400 ? 'Ensure this field' : 'An active, verified buyer',
        ),
        findsOneWidget,
      );
      expect(find.text('Review saved.'), findsNothing);
    });
  }

  testWidgets(
    'duplicate response reconciles the existing review on dismissal',
    (tester) async {
      var attempted = false;
      mock((request) async {
        if (request.method == 'GET') {
          return attempted ? jsonResponse(reviewJson()) : jsonResponse({}, 404);
        }
        attempted = true;
        return jsonResponse({'error': 'This order already has a review.'}, 400);
      });
      await show(tester, section());
      await tester.tap(find.text('Rate Farmer'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('review-star-5')));
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('This order already has a review.'), findsOneWidget);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Fresh produce'), findsOneWidget);
      expect(find.text('Rate Farmer'), findsNothing);
    },
  );

  test(
    'pagination keeps server summary, rejects duplicate loads, retries failed next page',
    () async {
      final release = Completer<void>();
      var failSecond = true;
      final pages = <String>[];
      mock((request) async {
        expect(request.url.path, '/api/farmers/8/reviews/');
        expect(request.url.queryParameters['page_size'], '20');
        final page = request.url.queryParameters['page']!;
        pages.add(page);
        if (page == '1') {
          await release.future;
          return jsonResponse(
            reviewPage([
              reviewJson(),
            ], next: 'https://example.invalid/api/farmers/8/reviews/?page=2'),
          );
        }
        if (failSecond) return jsonResponse({}, 503);
        return jsonResponse(reviewPage([reviewJson(), reviewJson(id: 2)]));
      });
      final provider = FarmerReviewsProvider(8);
      addTearDown(provider.dispose);
      final first = provider.load();
      await provider.load();
      release.complete();
      await first;
      expect(pages, ['1']);
      expect(provider.summary!.average, 3.5);
      expect(provider.summary!.count, 21);
      await provider.load(more: true);
      expect(provider.error, isNotNull);
      expect(provider.reviews, hasLength(1));
      failSecond = false;
      await provider.load(more: true);
      expect(provider.error, isNull);
      expect(provider.reviews, hasLength(2));
      expect(provider.hasMore, isFalse);
      expect(pages, ['1', '2', '2']);
    },
  );

  testWidgets(
    'farmer profile uses authenticated user ID and can clear a reply',
    (tester) async {
      var saved = reviewJson(reply: 'Thank you');
      var profileLoads = 0;
      mock((request) async {
        if (request.url.path == '/api/profile/') {
          profileLoads++;
          return jsonResponse({
            'id': 900,
            'role': 'farmer',
            'full_name': 'Farmer',
            'avg_rating': 3.5,
            'rating_count': 21,
          });
        }
        if (request.url.path == '/api/farmers/8/reviews/') {
          return jsonResponse(reviewPage([saved]));
        }
        expect(request.url.path, '/api/reviews/1/reply/');
        expect(request.method, 'POST');
        expect(jsonDecode(request.body), {'farmer_reply': ''});
        saved = reviewJson(reply: '');
        return jsonResponse(saved);
      });
      await show(tester, const FarmerProfileScreen(), role: 'farmer');
      expect(find.text('3.5/5 · 21 reviews'), findsOneWidget);
      await tester.tap(find.text('Farmer ratings'));
      await tester.pumpAndSettle();
      expect(find.text('My Reviews'), findsOneWidget);
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();
      expect(find.text('Thank you'), findsWidgets);
      await tester.enterText(find.byType(TextField), '');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Thank you'), findsNothing);
      expect(find.text('Reply saved.'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(profileLoads, 2);
    },
  );

  testWidgets(
    'crop rating opens paginated reviews with buyer Urdu and RTL preserved',
    (tester) async {
      mock((request) async {
        if (request.url.path == '/api/crops/favourites/') {
          return jsonResponse({'count': 0, 'next': null, 'results': []});
        }
        expect(request.url.path, '/api/farmers/8/reviews/');
        return jsonResponse(
          reviewPage(
            [reviewJson()],
            next: request.url.queryParameters['page'] == '1'
                ? '/api/farmers/8/reviews/?page=2'
                : null,
          ),
        );
      });
      final crop = CropModel.fromJson({
        'id': 1,
        'farmer': 8,
        'name': 'Wheat',
        'avg_rating': 3.5,
        'rating_count': 21,
      });
      await show(tester, BuyerCropDetailScreen(crop: crop), locale: 'ur');
      expect(find.text('3.5/5 · 21 جائزے'), findsOneWidget);
      await tester.ensureVisible(find.text('کسان کی درجہ بندی'));
      await tester.tap(find.text('کسان کی درجہ بندی'));
      await tester.pumpAndSettle();
      expect(find.byType(FarmerReviewsScreen), findsOneWidget);
      expect(find.text('کسان کے جائزے'), findsOneWidget);
      expect(
        Directionality.of(tester.element(find.byType(FarmerReviewsScreen))),
        TextDirection.rtl,
      );
      await tester.tap(find.text('مزید دیکھیں'));
      await tester.pumpAndSettle();
      expect(find.text('مزید دیکھیں'), findsNothing);
      await tester.tap(find.text('جائزے میں ترمیم کریں'));
      await tester.pumpAndSettle();
      expect(
        find.text('تبصرہ (اختیاری، زیادہ سے زیادہ 500 حروف)'),
        findsOneWidget,
      );
      expect(
        Directionality.of(tester.element(find.byType(ReviewEditorSheet))),
        TextDirection.rtl,
      );
      await tester.tap(find.text('منسوخ'));
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'empty farmer reviews show no invented average and no reply action',
    (tester) async {
      mock(
        (_) async => jsonResponse({
          'count': 0,
          'next': null,
          'previous': null,
          'results': [],
          'avg_rating': null,
          'rating_count': 0,
        }),
      );
      final provider = FarmerReviewsProvider(8);
      addTearDown(provider.dispose);
      await show(
        tester,
        ChangeNotifierProvider.value(
          value: provider,
          child: const FarmerReviewsScreen(),
        ),
        role: 'farmer',
      );
      expect(find.text('No reviews yet'), findsWidgets);
      expect(find.textContaining('/5'), findsNothing);
      expect(find.text('Reply'), findsNothing);
    },
  );

  testWidgets(
    'comment limit is enforced and exactly 500 characters are accepted',
    (tester) async {
      var posts = 0;
      mock((request) async {
        if (request.method == 'GET') return jsonResponse({}, 404);
        posts++;
        final body = jsonDecode(request.body);
        expect((body['comment'] as String).length, 500);
        return jsonResponse(reviewJson(comment: body['comment']), 201);
      });
      await show(tester, section());
      await tester.tap(find.text('Rate Farmer'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('review-star-5')));
      await tester.enterText(find.byType(TextField), 'a' * 501);
      expect(
        tester
            .widget<TextField>(find.byType(TextField))
            .controller!
            .text
            .length,
        500,
      );
      // Django counts code points; a grapheme can contain several.
      await tester.enterText(find.byType(TextField), 'a\u0301' * 251);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(posts, 0);
      expect(
        find.text('Comments must be 500 characters or fewer.'),
        findsOneWidget,
      );
      await tester.enterText(find.byType(TextField), 'a' * 500);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(posts, 1);
      expect(find.byType(ReviewEditorSheet), findsNothing);
    },
  );

  testWidgets(
    'farmer can reply to a hidden participant review without un-hiding it',
    (tester) async {
      var saved = reviewJson(hidden: true);
      mock((request) async {
        if (request.method == 'GET') return jsonResponse(saved);
        expect(request.url.path, '/api/reviews/1/reply/');
        expect(jsonDecode(request.body), {'farmer_reply': 'Thank you'});
        saved = reviewJson(hidden: true, reply: 'Thank you');
        return jsonResponse(saved);
      });
      await show(tester, section(), role: 'farmer');
      expect(find.text('Edit Review'), findsNothing);
      expect(find.text('Rate Farmer'), findsNothing);
      await tester.tap(find.text('Reply'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Thank you');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(
        find.text('Hidden from public reviews by moderation.'),
        findsOneWidget,
      );
      expect(find.text('Thank you'), findsOneWidget);
    },
  );

  testWidgets(
    'reviews list initial API failure offers retry, not an empty success',
    (tester) async {
      var calls = 0;
      mock((_) async {
        if (++calls == 1) return jsonResponse({'detail': 'Forbidden'}, 403);
        return jsonResponse({
          'count': 0,
          'next': null,
          'previous': null,
          'results': [],
          'avg_rating': null,
          'rating_count': 0,
        });
      });
      final provider = FarmerReviewsProvider(8);
      addTearDown(provider.dispose);
      await show(
        tester,
        ChangeNotifierProvider.value(
          value: provider,
          child: const FarmerReviewsScreen(),
        ),
      );
      expect(find.text('No reviews yet'), findsNothing);
      expect(
        find.text('You do not have permission to perform this review action.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No reviews yet'), findsWidgets);
      expect(calls, 2);
    },
  );

  testWidgets('Urdu rating sheet handles keyboard inset on a narrow display', (
    tester,
  ) async {
    mock((_) async => jsonResponse({}, 404));
    await show(tester, section(), locale: 'ur');
    tester.view.physicalSize = const Size(320, 700);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.tap(find.text('کسان کی درجہ بندی کریں'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('محفوظ کریں'));
    await tester.tap(find.text('محفوظ کریں'));
    await tester.pumpAndSettle();
    expect(
      find.text('براہ کرم 1 سے 5 ستاروں میں درجہ بندی منتخب کریں۔'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('منسوخ'));
    await tester.tap(find.text('منسوخ'));
    await tester.pumpAndSettle();
  });

  test(
    'unchanged edit sends no PATCH and disposed providers ignore late loads',
    () async {
      var calls = 0;
      final pending = Completer<http.Response>();
      mock((_) {
        calls++;
        return pending.future;
      });
      final existing = ReviewModel.fromJson(reviewJson());
      expect(
        await ReviewService().edit(existing, 5, 'Fresh produce'),
        same(existing),
      );
      expect(calls, 0);
      final provider = OrderReviewProvider('7');
      final loaded = provider.load();
      provider.dispose();
      pending.complete(jsonResponse(reviewJson()));
      await loaded;
      expect(provider.review, isNull);
    },
  );
}
