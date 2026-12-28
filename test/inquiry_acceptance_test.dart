import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/providers/crop_provider.dart' show CropProvider;
import 'package:agriconnect/providers/inquiry_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/providers/order_provider.dart';
import 'package:agriconnect/screens/farmer/farmer_inquiry_detail_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const unconfirmed =
    'Could not confirm inquiry acceptance. Refresh inquiries before trying again.';

Map<String, dynamic> inquiry(bool accepted) => {
  'id': 23,
  'status': accepted ? 'accepted' : 'pending',
  'order_id': accepted ? 7 : null,
  'crop_name': 'Wheat',
  'crop_unit': 'kg',
  'buyer_name': 'Buyer',
  'quantity_requested': '2.00',
  'offered_price': '50.00',
  'message': 'Interested',
  'delivery_date': '2027-01-15',
};

Map<String, dynamic> acceptedResponse() => {
  'message': 'Inquiry accepted successfully.',
  'conversation_id': 9,
  'conversation_created': true,
  'order_id': 7,
  'data': inquiry(true),
};

http.Response reply(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient previous;
  late InquiryProvider provider;
  late Future<http.Response> Function() accept;
  late bool serverAccepted;
  late int patches;
  late int listLoads;
  late int orderLoads;
  late int dashboardLoads;
  late List<RouteSettings> routes;

  setUp(() {
    previous = ApiService.client;
    serverAccepted = false;
    patches = listLoads = orderLoads = dashboardLoads = 0;
    routes = [];
    accept = () async {
      serverAccepted = true;
      return reply(acceptedResponse());
    };
    FlutterSecureStorage.setMockInitialValues({'access_token': 'test-access'});
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ApiService.client.close();
    ApiService.client = previous;
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(600, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    ApiService.client = SessionClient(
      MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer test-access');
        switch (request.url.path) {
          case '/api/inquiries/':
            expect(request.method, 'GET');
            listLoads++;
            return reply([inquiry(serverAccepted)]);
          case '/api/inquiries/23/accept/':
            expect(request.method, 'PATCH');
            expect(jsonDecode(request.body), {});
            patches++;
            return accept();
          case '/api/orders/':
            orderLoads++;
            return reply([
              {
                'id': 7,
                'status': 'confirmed',
                'inquiry_id': 23,
                'inquiry_status': 'accepted',
                'delivery_date': '2027-01-15',
              },
            ]);
          case '/api/farmer/dashboard-stats/':
            dashboardLoads++;
            return reply({});
          default:
            throw StateError('Unexpected request: ${request.url.path}');
        }
      }),
    );
    provider = InquiryProvider();
    addTearDown(provider.dispose);
    await provider.fetchFarmerInquiries();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ChangeNotifierProvider(create: (_) => OrderProvider()),
          ChangeNotifierProvider(create: (_) => CropProvider()),
        ],
        child: MaterialApp(
          home: const FarmerInquiryDetailScreen(inquiryId: '23'),
          onGenerateRoute: (settings) {
            routes.add(settings);
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => const Scaffold(body: Text('Order route')),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Accept Inquiry'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'rapid taps submit once and navigate only after confirmed acceptance',
    (tester) async {
      final release = Completer<void>();
      accept = () async {
        await release.future;
        serverAccepted = true;
        return reply(acceptedResponse());
      };
      await open(tester);
      await tester.tap(find.text('Accept Inquiry'));
      await tester.tap(find.text('Accept Inquiry'));
      await tester.pump();
      await tester.tap(find.text('Accept Inquiry'));
      await tester.pump();
      expect(provider.isActionLoading, isTrue);
      expect(await provider.acceptInquiry('23'), isNull);
      expect(patches, 1);
      expect(provider.getInquiryById('23')!.status, 'pending');
      expect(routes, isEmpty);
      release.complete();
      await tester.pumpAndSettle();
      expect(patches, 1);
      expect(provider.isActionLoading, isFalse);
      expect(provider.getInquiryById('23')!.status, 'accepted');
      expect(provider.getInquiryById('23')!.orderId, 7);
      expect(provider.getInquiryById('23')!.deliveryDate, '2027-01-15');
      expect(routes, hasLength(1));
      expect(routes.single.name, '/order-detail');
      expect(routes.single.arguments, '7');
      expect(listLoads, 2);
      expect(orderLoads, 1);
      expect(dashboardLoads, 1);
      expect(await provider.acceptInquiry('23'), isNull);
      expect(patches, 1);
    },
  );

  final failures = <String, (Future<http.Response> Function(), String)>{
    'already processed': (
      () async =>
          reply({'error': 'Only pending inquiries can be accepted.'}, 400),
      'Unable to accept inquiry: Only pending inquiries can be accepted.',
    ),
    'existing order': (
      () async =>
          reply({'error': 'An order already exists for this inquiry.'}, 400),
      'Unable to accept inquiry: An order already exists for this inquiry.',
    ),
    'insufficient stock': (
      () async => reply({'error': 'Crop stock is too low.'}, 400),
      'Unable to accept inquiry: Crop stock is too low.',
    ),
    'unauthorized farmer': (
      () async => reply({
        'error': 'Only the crop farmer can accept this inquiry.',
      }, 403),
      'Unable to accept inquiry: Only the crop farmer can accept this inquiry.',
    ),
    'network failure': (
      () async =>
          throw http.ClientException('Connection reset at internal-host'),
      unconfirmed,
    ),
    'timeout': (
      () async => throw TimeoutException('internal timeout details'),
      unconfirmed,
    ),
    'server failure': (
      () async => http.Response('<html>internal failure</html>', 503),
      unconfirmed,
    ),
    'missing order ID': (
      () async => reply({
        'data': {...inquiry(true), 'order_id': null},
      }),
      unconfirmed,
    ),
    'invalid order ID': (
      () async => reply({
        'order_id': -1,
        'data': {...inquiry(true), 'order_id': -1},
      }),
      unconfirmed,
    ),
    'conflicting order IDs': (
      () async => reply({...acceptedResponse(), 'order_id': 8}),
      unconfirmed,
    ),
    'unconfirmed inquiry status': (
      () async => reply({'order_id': 7, 'data': inquiry(false)}),
      unconfirmed,
    ),
  };

  for (final entry in failures.entries) {
    testWidgets(
      '${entry.key} keeps inquiry unchanged, blocks navigation and allows retry',
      (tester) async {
        accept = entry.value.$1;
        await open(tester);
        final original = provider.getInquiryById('23')!.toJson();
        await tester.tap(find.text('Accept Inquiry'));
        await tester.pumpAndSettle();
        expect(provider.errorMessage, entry.value.$2);
        expect(find.text(entry.value.$2), findsOneWidget);
        expect(find.textContaining('Exception:'), findsNothing);
        expect(find.byType(FarmerInquiryDetailScreen), findsOneWidget);
        expect(find.text('Order route'), findsNothing);
        expect(provider.getInquiryById('23')!.toJson(), original);
        expect(provider.isActionLoading, isFalse);
        expect(routes, isEmpty);
        expect(listLoads, 1);
        expect(orderLoads, 0);
        expect(dashboardLoads, 0);
        expect(patches, 1);

        accept = () async {
          serverAccepted = true;
          return reply(acceptedResponse());
        };
        await tester.tap(find.text('Accept Inquiry'));
        await tester.pumpAndSettle();
        expect(patches, 2);
        expect(routes, hasLength(1));
        expect(routes.single.name, '/order-detail');
        expect(routes.single.arguments, '7');
        expect(provider.errorMessage, isNull);
        expect(provider.isActionLoading, isFalse);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
