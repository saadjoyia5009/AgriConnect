import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/app.dart';
import 'package:agriconnect/models/inquiry_model.dart';
import 'package:agriconnect/models/order_model.dart';
import 'package:agriconnect/providers/buyer_inquiry_provider.dart';
import 'package:agriconnect/providers/inquiry_provider.dart';
import 'package:agriconnect/providers/order_provider.dart';
import 'package:agriconnect/screens/buyer/buyer_dashboard_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/utils/delivery_date.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Fields and transitions from inquiries/serializers.py and OrderStatusView.
Map<String, dynamic> order(String status) => {
  'id': 7,
  'inquiry_id': 23,
  'inquiry_status': status == 'completed' ? 'completed' : 'accepted',
  'delivery_date': '2027-01-15',
  'crop': {'name': 'Wheat'},
  'quantity': '2.00',
  'total_price': '100.00',
  'status': status,
};

Map<String, dynamic> inquiry(String status) => {
  'id': 23,
  'order_id': 7,
  'status': status,
  'delivery_date': '2027-01-15',
};

http.Response reply(Object data, [int status = 200]) =>
    http.Response(jsonEncode(data), status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient previous;
  setUp(() {
    previous = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({'access_token': 'test-access'});
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() {
    if (previous != ApiService.client) ApiService.client.close();
    ApiService.client = previous;
  });

  void handle(Future<http.Response> Function(http.Request) handler) {
    ApiService.client = SessionClient(MockClient(handler));
  }

  test('order and inquiry retain calendar dates and tolerate null dates', () {
    final model = OrderModel.fromJson(order('ready'));
    expect(model.inquiryId, '23');
    expect(model.inquiryStatus, 'accepted');
    expect(formatDeliveryDate(model.deliveryDate), '15/01/2027');
    final farmer = InquiryModel.fromJson(inquiry('accepted'));
    expect(farmer.copyWith(status: 'completed').deliveryDate, '2027-01-15');
    expect(
      formatDeliveryDate(
        OrderModel.fromJson({'delivery_date': null}).deliveryDate,
      ),
      '—',
    );
    expect(formatDeliveryDate('2027-02-30'), '—');
  });

  testWidgets(
    'buyer confirms receipt once and order and inquiry move to history',
    (tester) async {
      var status = 'delivered';
      var patches = 0;
      var orderLoads = 0;
      var inquiryLoads = 0;
      final release = Completer<void>();
      handle((request) async {
        expect(request.headers['authorization'], 'Bearer test-access');
        switch (request.url.path) {
          case '/api/session/':
            return reply({'id': 9, 'role': 'buyer'});
          case '/api/crops/marketplace/':
            return reply({'count': 0, 'next': null, 'previous': null, 'results': []});
          case '/api/crops/favourites/':
            return reply({'count': 0, 'next': null, 'previous': null, 'results': []});
          case '/api/inquiries/':
            inquiryLoads++;
            return reply([inquiry(order(status)['inquiry_status'])]);
          case '/api/orders/':
            orderLoads++;
            return reply([order(status)]);
          case '/api/orders/7/':
            return reply(order(status));
          case '/api/orders/7/review/':
            return reply({'detail': 'Not found.'}, 404);
          case '/api/orders/7/status/':
            expect(request.method, 'PATCH');
            expect(jsonDecode(request.body), {
              'status': 'completed',
              'note': '',
            });
            patches++;
            await release.future;
            status = 'completed';
            return reply(order(status));
          default:
            throw StateError('Unexpected request: ${request.url.path}');
        }
      });

      await tester.pumpWidget(const AgriConnectApp());
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(BuyerDashboardScreen));
      final inquiries = context.read<BuyerInquiryProvider>();
      final orders = context.read<OrderProvider>();
      await inquiries.fetchBuyerInquiries();
      expect(inquiries.filteredInquiries.single.isAccepted, isTrue);
      Navigator.pushNamed(context, '/orders');
      await tester.pumpAndSettle();
      expect(find.textContaining('15/01/2027'), findsOneWidget);
      await tester.tap(find.text('Wheat'));
      await tester.pumpAndSettle();
      expect(find.text('15/01/2027'), findsOneWidget);
      await tester.tap(find.text('Confirm Received'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yes'));
      await tester.pumpAndSettle();
      expect(orders.isActionLoading, isTrue);
      expect(await orders.updateStatus('7', 'completed'), isNull);
      expect(inquiries.filteredInquiries.single.isAccepted, isTrue);
      release.complete();
      await tester.pumpAndSettle();
      expect(patches, 1);
      expect(find.text('Confirm Received'), findsNothing);
      expect(find.text('Rate Farmer'), findsOneWidget);
      expect(inquiries.filteredInquiries, isEmpty);
      inquiries.changeTab('Completed');
      expect(inquiries.filteredInquiries.single.isCompleted, isTrue);
      expect(inquiryLoads, 2);
      expect(orderLoads, 2);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(orderLoads, 3);
      expect(find.text('Wheat'), findsNothing);
      await tester.tap(find.text('Completed'));
      await tester.pumpAndSettle();
      expect(find.text('Wheat'), findsOneWidget);
    },
  );

  testWidgets('stalled completion reloads preserve confirmed state', (
    tester,
  ) async {
    final stalledOrders = Completer<http.Response>();
    final stalledInquiries = Completer<http.Response>();
    var inquiryLoads = 0;
    handle((request) async {
      if (request.method == 'PATCH') return reply(order('completed'));
      if (request.url.path == '/api/orders/') return stalledOrders.future;
      if (++inquiryLoads == 1) return reply([inquiry('accepted')]);
      return stalledInquiries.future;
    });
    final farmer = InquiryProvider();
    final orders = OrderProvider(onOrderChanged: farmer.syncOrder);
    addTearDown(farmer.dispose);
    addTearDown(orders.dispose);
    await farmer.fetchFarmerInquiries();
    OrderModel? result;
    final action = orders
        .updateStatus('7', 'completed')
        .then((value) => result = value);
    await tester.pump();
    expect(orders.isActionLoading, isTrue);
    await tester.pump(const Duration(seconds: 36));
    expect(orders.isActionLoading, isFalse);
    await action;
    expect(result?.status, 'completed');
    expect(orders.orders.single.status, 'completed');
    expect(farmer.getInquiryById('23')?.status, 'completed');
    expect(orders.errorMessage, isNotNull);
    expect(farmer.errorMessage, isNotNull);
    stalledOrders.complete(reply([order('delivered')]));
    stalledInquiries.complete(reply([inquiry('accepted')]));
    await tester.pump();
    expect(orders.orders.single.status, 'completed');
    expect(farmer.getInquiryById('23')?.status, 'completed');
  });

  test(
    'confirmed completion survives failed reloads and late active responses',
    () async {
      final old = Completer<http.Response>();
      final started = Completer<void>();
      var loads = 0;
      handle((request) async {
        if (request.method == 'PATCH') return reply(order('completed'));
        if (request.url.path == '/api/inquiries/') {
          loads++;
          if (loads == 1) return reply([inquiry('accepted')]);
          if (loads == 2) {
            started.complete();
            return old.future;
          }
        }
        return reply({'detail': 'Unavailable'}, 503);
      });
      final buyer = BuyerInquiryProvider();
      final orders = OrderProvider(onOrderChanged: buyer.syncOrder);
      await buyer.fetchBuyerInquiries();
      final late = buyer.fetchBuyerInquiries();
      await started.future;
      final result = await orders.updateStatus('7', 'completed');
      old.complete(reply([inquiry('accepted')]));
      await late;
      expect(result?.status, 'completed');
      expect(orders.orders.single.status, 'completed');
      expect(buyer.getInquiryById('23')?.isCompleted, isTrue);
      expect(buyer.errorMessage, isNotNull);
      expect(orders.errorMessage, isNotNull);
    },
  );

  test(
    'a rejected or inconsistent completion leaves the accepted inquiry intact',
    () async {
      var patches = 0;
      handle((request) async {
        if (request.url.path == '/api/inquiries/') {
          return reply([inquiry('accepted')]);
        }
        if (request.method == 'GET') return reply([order('delivered')]);
        patches++;
        if (patches == 1) {
          return reply({'error': 'Invalid order status transition.'}, 400);
        }
        return reply({...order('completed'), 'inquiry_status': 'accepted'});
      });
      final buyer = BuyerInquiryProvider();
      final orders = OrderProvider(onOrderChanged: buyer.syncOrder);
      await buyer.fetchBuyerInquiries();
      await orders.fetchOrders();
      for (var attempt = 0; attempt < 2; attempt++) {
        expect(await orders.updateStatus('7', 'completed'), isNull);
        expect(orders.errorMessage, isNotNull);
        expect(orders.isActionLoading, isFalse);
        expect(orders.orders.single.status, 'delivered');
        expect(buyer.filteredInquiries.single.isAccepted, isTrue);
      }
      expect(patches, 2);
    },
  );

  test(
    'farmer ready and delivered transitions refresh both lists and keep the inquiry active',
    () async {
      var status = 'confirmed';
      var reloads = 0;
      handle((request) async {
        if (request.url.path == '/api/inquiries/') {
          reloads++;
          return reply([inquiry('accepted')]);
        }
        if (request.url.path == '/api/orders/') return reply([order(status)]);
        expect(request.url.path, '/api/orders/7/status/');
        expect(request.method, 'PATCH');
        status = jsonDecode(request.body)['status'] as String;
        return reply(order(status));
      });
      final farmer = InquiryProvider()..changeFilter('Active');
      final orders = OrderProvider(onOrderChanged: farmer.syncOrder);
      for (final next in ['ready', 'delivered']) {
        final updated = await orders.updateStatus('7', next);
        expect(updated?.status, next);
        expect(orders.orders.single.status, next);
        expect(farmer.filteredInquiries.single.status, 'accepted');
      }
      expect(reloads, 2);
    },
  );

  test(
    'cancellation keeps the inquiry accepted and farmer reload moves completed deals to History',
    () async {
      var status = 'ready';
      var otherStatus = 'accepted';
      handle((request) async {
        if (request.url.path == '/api/orders/7/cancel/') {
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {'reason': 'No longer needed'});
          status = 'cancelled';
          return reply(order(status));
        }
        if (request.url.path == '/api/orders/') return reply([order(status)]);
        return reply([
          inquiry('accepted'),
          {'id': 24, 'order_id': 8, 'status': otherStatus},
        ]);
      });
      final farmer = InquiryProvider()..changeFilter('Active');
      final orders = OrderProvider(onOrderChanged: farmer.syncOrder);
      await farmer.fetchFarmerInquiries();
      expect(farmer.filteredInquiries, hasLength(2));
      expect(
        (await orders.cancelOrder('7', 'No longer needed'))?.status,
        'cancelled',
      );
      expect(farmer.filteredInquiries, hasLength(2));
      otherStatus = 'completed';
      await farmer.fetchFarmerInquiries();
      expect(farmer.filteredInquiries.single.id, '23');
      farmer.changeFilter('History');
      expect(farmer.filteredInquiries.single.id, '24');
    },
  );
}
