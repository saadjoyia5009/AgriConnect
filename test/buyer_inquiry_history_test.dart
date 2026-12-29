import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/app.dart';
import 'package:agriconnect/models/crop_model.dart';
import 'package:agriconnect/providers/buyer_inquiry_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/buyer/buyer_dashboard_screen.dart';
import 'package:agriconnect/screens/buyer/buyer_inquiries_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response reply(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

Map<String, dynamic> inquiry(int id, String name, String status) => {
  'id': id,
  'crop': id,
  'crop_name': name,
  'crop_unit': 'kg',
  'farmer': 4,
  'farmer_name': 'Farmer',
  'buyer': 9,
  'quantity_requested': '2.00',
  'offered_price': '20.00',
  'status': status,
  'created_at': '2026-11-30T12:00:00Z',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;

  setUp(() {
    original = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({'access_token': 'buyer-token'});
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    if (ApiService.client != original) ApiService.client.close();
    ApiService.client = original;
  });

  void install(Future<http.Response> Function(http.Request) handle) {
    ApiService.client = SessionClient(
      MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer buyer-token');
        switch (request.url.path) {
          case '/api/session/':
            return reply({'id': 9, 'role': 'buyer'});
          case '/api/crops/marketplace/':
            return reply({'count': 0, 'next': null, 'previous': null, 'results': []});
          case '/api/crops/favourites/':
            return reply({'count': 0, 'next': null, 'previous': null, 'results': []});
          case '/api/inquiries/':
            return handle(request);
          default:
            fail('Unexpected request ${request.url.path}');
        }
      }),
    );
  }

  Future<void> openHistory(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ChangeNotifierProvider(create: (_) => BuyerInquiryProvider()),
        ],
        child: const MaterialApp(home: BuyerInquiriesScreen()),
      ),
    );
  }

  testWidgets(
    'a submitted inquiry is active on entry and after restarting the app',
    (tester) async {
      final saved = <Map<String, dynamic>>[];
      var loads = 0;
      install((request) async {
        if (request.method == 'POST') {
          saved.add(inquiry(1, 'Wheat', 'pending'));
          return reply({'data': saved.single}, 201);
        }
        expect(request.method, 'GET');
        loads++;
        return reply(saved);
      });
      for (var launch = 0; launch < 2; launch++) {
        await tester.pumpWidget(const AgriConnectApp());
        await tester.pumpAndSettle();
        final provider = tester
            .element(find.byType(BuyerDashboardScreen))
            .read<BuyerInquiryProvider>();
        expect(provider.allInquiries, isEmpty);
        if (launch == 0) {
          provider.changeTab('Completed');
          expect(
            await provider.sendInquiry(
              crop: CropModel.fromJson({'id': 1}),
              quantity: '2',
              offerPrice: '20',
              deliveryDate: '2027-01-15',
              message: 'Interested',
            ),
            isTrue,
          );
        }
        await tester.tap(find.byIcon(Icons.assignment_rounded).first);
        await tester.pumpAndSettle();
        expect(find.byType(BuyerInquiriesScreen), findsOneWidget);
        expect(loads, launch + 1);
        expect(find.text('Wheat'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      }
    },
  );

  testWidgets(
    'first frame loads, failure offers retry, and empty history can refresh',
    (tester) async {
      final first = Completer<http.Response>();
      var loads = 0;
      install((request) async {
        expect(request.method, 'GET');
        switch (++loads) {
          case 1:
            return first.future;
          case 2:
            return reply([]);
          default:
            return reply([inquiry(2, 'Rice', 'accepted')]);
        }
      });
      await openHistory(tester);
      expect(find.text('No inquiries found'), findsNothing);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      first.complete(reply({'detail': 'Unavailable'}, 503));
      await tester.pumpAndSettle();
      expect(find.text('No inquiries found'), findsNothing);
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('No inquiries found'), findsOneWidget);
      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 360));
      await tester.pumpAndSettle();
      expect(loads, 3);
      expect(find.text('Rice'), findsOneWidget);
    },
  );

  testWidgets(
    'a timed-out entry can retry and a late result cannot overwrite history',
    (tester) async {
      final late = Completer<http.Response>();
      var loads = 0;
      install((_) async {
        if (++loads == 1) return late.future;
        return reply([inquiry(1, 'Wheat', 'pending')]);
      });
      await openHistory(tester);
      await tester.pump();
      await tester.pump(const Duration(seconds: 36));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      late.complete(reply([]));
      await tester.pumpAndSettle();
      expect(find.text('Wheat'), findsOneWidget);
      expect(loads, 2);
    },
  );

  testWidgets('return from details reloads changed inquiry status', (
    tester,
  ) async {
    var loads = 0;
    install(
      (_) async =>
          reply([inquiry(1, 'Wheat', ++loads == 1 ? 'pending' : 'rejected')]),
    );
    await openHistory(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Details'));
    await tester.pumpAndSettle();
    expect(find.text('Inquiry Details'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(loads, 2);
    expect(find.text('No inquiries found'), findsOneWidget);
    await tester.tap(find.text('Completed'));
    await tester.pumpAndSettle();
    expect(find.text('Wheat'), findsOneWidget);
  });

  testWidgets(
    'pull to refresh updates short lists and keeps the selected tab',
    (tester) async {
      var loads = 0;
      install(
        (_) async => reply([
          inquiry(1, 'Wheat', ++loads == 1 ? 'accepted' : 'completed'),
          inquiry(2, 'Rice', 'rejected'),
        ]),
      );
      await openHistory(tester);
      await tester.pumpAndSettle();
      expect(find.text('Wheat'), findsOneWidget);
      expect(find.text('Rice'), findsNothing);
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();
      expect(loads, 1);
      expect(find.text('Rice'), findsOneWidget);
      expect(find.text('Wheat'), findsNothing);
      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 360));
      await tester.pumpAndSettle();
      expect(loads, 2);
      expect(find.text('Wheat'), findsOneWidget);
      await tester.tap(find.text('Active'));
      await tester.pumpAndSettle();
      expect(find.text('No inquiries found'), findsOneWidget);
    },
  );
}
