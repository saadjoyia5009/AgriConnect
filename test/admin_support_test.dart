import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/app.dart';
import 'package:agriconnect/screens/admin/admin_dashboard_screen.dart';
import 'package:agriconnect/screens/admin/admin_support_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const endpoint = '/api/admin/support/';

// SupportTicketSerializer returns the same ticket fields for list and PATCH.
Map<String, dynamic> ticket(
  int id,
  String? role, [
  String status = 'pending',
]) => {
  'id': id,
  'user_name': 'Sender $id',
  'user_role': role,
  'message': 'Request $id',
  'status': status,
  'status_display': const {
    'pending': 'Pending',
    'in_progress': 'In Progress',
    'resolved': 'Resolved',
  }[status],
  'created_at': '2026-01-02T12:00:00Z',
  'updated_at': '2026-01-02T13:00:00Z',
  'resolved_at': status == 'resolved' ? '2026-01-02T13:00:00Z' : null,
};

http.Response reply(Object body, [int code = 200]) =>
    http.Response(jsonEncode(body), code);

http.Response page(List<Map<String, dynamic>> tickets, {String? next}) => reply(
  {'count': tickets.length, 'next': next, 'previous': null, 'results': tickets},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;
  late Future<http.Response> Function(http.Request) support;
  late List<http.Request> requests;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'access_token': 'admin-token'});
    original = ApiService.client;
    requests = [];
  });
  tearDown(() {
    if (ApiService.client != original) ApiService.client.close();
    ApiService.client = original;
  });

  Future<void> open(WidgetTester tester, {bool dashboard = false}) async {
    ApiService.client = SessionClient(
      MockClient((request) async {
        if (request.url.path == '/api/session/') {
          return reply({'id': 1, 'role': 'admin', 'can_access_admin': true});
        }
        if (request.url.path.startsWith(endpoint)) {
          requests.add(request);
          return support(request);
        }
        return reply({});
      }),
    );
    tester.view.physicalSize = const Size(480, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    if (!dashboard) {
      await tester.pumpWidget(const MaterialApp(home: AdminSupportScreen()));
      await tester.pump();
      return;
    }
    await tester.pumpWidget(const AgriConnectApp());
    await tester.pumpAndSettle();
    expect(find.byType(AdminDashboardScreen), findsOneWidget);
    expect(requests, isEmpty);
    final action = find.text('Customer Support');
    await tester.scrollUntilVisible(
      action,
      300,
      scrollable: find
          .descendant(
            of: find.byType(AdminDashboardScreen),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.byType(AdminSupportScreen), findsOneWidget);
  }

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.byIcon(Icons.arrow_drop_down).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'dashboard opens the guarded inbox and loads roles across pages',
    (tester) async {
      support = (request) async => request.url.queryParameters['page'] == '2'
          ? page([ticket(3, 'admin'), ticket(4, null)])
          : page([
              ticket(1, 'farmer'),
              ticket(2, 'buyer'),
            ], next: 'https://example.org/api/admin/support/?page=2');
      await open(tester, dashboard: true);
      expect(requests, hasLength(2));
      for (final request in requests) {
        expect(request.headers['authorization'], 'Bearer admin-token');
        expect(request.method, 'GET');
        expect(request.url.path, endpoint);
        expect(request.url.host, isNot('example.org'));
      }
      expect(find.text('4 pending requests'), findsOneWidget);
      expect(find.text('Farmer'), findsOneWidget);
      expect(find.text('Buyer'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      await tester.ensureVisible(find.text('Request 4'));
      await tester.pumpAndSettle();
      expect(find.text('Role unavailable'), findsOneWidget);
      await tester.tap(find.text('Request 4'));
      await tester.pumpAndSettle();
      expect(find.text('Role unavailable'), findsNWidgets(2));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(AdminDashboardScreen), findsOneWidget);
    },
  );

  testWidgets('loading, failure, invalid response, retry and empty refresh', (
    tester,
  ) async {
    final initial = Completer<http.Response>();
    support = (_) => initial.future;
    await open(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('0 pending requests'), findsNothing);
    initial.complete(reply({'detail': 'Temporarily unavailable'}, 503));
    await tester.pumpAndSettle();
    expect(find.text('Temporarily unavailable'), findsOneWidget);
    support = (_) async => reply({
      'results': [null],
    });
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Failed to load support requests'), findsOneWidget);
    expect(find.text('No support requests'), findsNothing);
    support = (_) async => page([]);
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No support requests'), findsOneWidget);
    support = (_) async =>
        page([ticket(1, '  '), ticket(2, null)..remove('user_role')]);
    await tester.drag(find.byType(RefreshIndicator), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(find.text('Role unavailable'), findsNWidgets(2));
    expect(requests, hasLength(4));
  });

  testWidgets(
    'status updates submit once, re-filter and refresh from the API',
    (tester) async {
      final patch = Completer<http.Response>();
      support = (request) async =>
          request.method == 'PATCH' ? patch.future : page([ticket(5, 'buyer')]);
      await open(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Pending'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request 5'));
      await tester.pumpAndSettle();
      await choose(tester, 'In Progress');
      await tester.tap(find.text('Update Status'));
      await tester.tap(find.text('Update Status'));
      await tester.pump();
      expect(requests, hasLength(2));
      expect(requests.last.method, 'PATCH');
      expect(requests.last.url.path, '${endpoint}5/');
      expect(requests.last.headers['authorization'], 'Bearer admin-token');
      expect(jsonDecode(requests.last.body), {'status': 'in_progress'});
      patch.complete(reply(ticket(5, 'farmer', 'in_progress')));
      await tester.pumpAndSettle();
      expect(find.text('0 pending requests'), findsOneWidget);
      expect(find.text('No support requests'), findsOneWidget);
      await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
      await tester.pumpAndSettle();
      expect(find.text('Farmer'), findsOneWidget);
      expect(find.text('In Progress'), findsNWidgets(2));
      support = (_) async => page([ticket(5, 'farmer', 'resolved')]);
      await tester.drag(find.byType(RefreshIndicator), const Offset(0, 420));
      await tester.pumpAndSettle();
      expect(find.text('Resolved'), findsNWidgets(2));
      expect(requests, hasLength(3));
      await tester.tap(find.text('Request 5'));
      await tester.pumpAndSettle();
      await choose(tester, 'Pending');
      support = (_) async => reply(ticket(5, 'farmer'));
      await tester.tap(find.text('Update Status'));
      await tester.pumpAndSettle();
      expect(jsonDecode(requests.last.body), {'status': 'pending'});
      expect(find.text('1 pending request'), findsOneWidget);
      expect(find.text('Pending'), findsNWidgets(2));
    },
  );

  testWidgets(
    'failed and unconfirmed PATCH keep the original ticket and allow retry',
    (tester) async {
      support = (_) async => page([ticket(6, 'buyer')]);
      await open(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Request 6'));
      await tester.pumpAndSettle();
      await choose(tester, 'Resolved');
      for (final response in [
        reply({'detail': 'Invalid status.'}, 400),
        reply({}),
        reply(ticket(9, 'farmer', 'resolved')),
        reply(ticket(6, 'buyer')),
      ]) {
        support = (_) async => response;
        await tester.tap(find.text('Update Status'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Failed to update status'), findsOneWidget);
        expect(find.text('1 pending request'), findsOneWidget);
        expect(find.text('Support request status updated.'), findsNothing);
      }
      support = (_) async => reply(ticket(6, 'buyer', 'resolved'));
      await tester.tap(find.text('Update Status'));
      await tester.pumpAndSettle();
      expect(jsonDecode(requests.last.body), {'status': 'resolved'});
      expect(find.text('Support request status updated.'), findsOneWidget);
      expect(find.text('Resolved'), findsNWidgets(2));
    },
  );

  testWidgets('M-12 denial removes the open ticket and protected inbox', (
    tester,
  ) async {
    support = (request) async => request.method == 'PATCH'
        ? reply({'detail': 'Primary administrator access is required.'}, 403)
        : page([ticket(7, 'farmer')]);
    await open(tester, dashboard: true);
    await tester.tap(find.text('Request 7'));
    await tester.pumpAndSettle();
    await choose(tester, 'Resolved');
    await tester.tap(find.text('Update Status'));
    await tester.pumpAndSettle();
    expect(find.byType(AdminSupportScreen), findsNothing);
    expect(find.text('Request 7'), findsNothing);
    expect(find.text('Update Status'), findsNothing);
    expect(
      find.text('Primary administrator access is required.'),
      findsOneWidget,
    );
  });
}
