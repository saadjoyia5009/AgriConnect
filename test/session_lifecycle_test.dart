import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/app.dart';
import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/screens/admin/admin_main_screen.dart';
import 'package:agriconnect/screens/auth/login_screen.dart';
import 'package:agriconnect/screens/buyer/buyer_dashboard_screen.dart';
import 'package:agriconnect/screens/farmer/farmer_dashboard_screen.dart';
import 'package:agriconnect/screens/language/language_selection_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/auth_service.dart';
import 'package:agriconnect/services/chat_service.dart';
import 'package:agriconnect/services/profile_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/utils/token_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response jsonResponse(Object value, [int status = 200]) =>
    http.Response(jsonEncode(value), status);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient previousClient;

  setUp(() {
    previousClient = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    if (ApiService.client != previousClient) ApiService.client.close();
    ApiService.client = previousClient;
  });

  void mock(Future<http.Response> Function(http.Request) handler) {
    ApiService.client = SessionClient(MockClient(handler));
  }

  Map<String, Object> user(String role) => {
    'id': 17,
    'username': 'Test account',
    'email': 'test@example.com',
    'role': role,
    'can_access_admin': role == 'admin',
    'google_login': role == 'buyer',
  };

  for (final role in ['farmer', 'buyer', 'admin']) {
    testWidgets('login persists a session and startup routes to $role', (
      tester,
    ) async {
      final requests = <String>[];
      void installClient() => mock((request) async {
        requests.add(request.url.path);
        if (request.url.path == '/api/login/') {
          expect(request.headers['authorization'], isNull);
          return jsonResponse({
            'user': user(role),
            'tokens': {'access': 'first-access', 'refresh': 'refresh'},
          });
        }
        if (request.url.path == '/api/token/refresh/') {
          expect(request.headers['authorization'], isNull);
          return jsonResponse({}, 401);
        }
        expect(request.headers['authorization'], 'Bearer first-access');
        if (request.url.path == '/api/session/') {
          return jsonResponse(user(role));
        }
        if (request.url.path == '/api/test-expiry/') {
          return jsonResponse({}, 401);
        }
        return jsonResponse(
          request.url.path.endsWith('/marketplace/')
              ? {'count': 0, 'next': null, 'previous': null, 'results': []}
              : <String, dynamic>{},
        );
      });

      installClient();
      final first = AuthProvider();
      expect(
        await first.login(email: 'test@example.com', password: 'test'),
        isTrue,
      );
      expect(first.canAccessAdmin, role == 'admin');
      expect(
        await const FlutterSecureStorage().read(key: 'access_token'),
        'first-access',
      );
      expect(
        await const FlutterSecureStorage().read(key: 'refresh_token'),
        'refresh',
      );
      first.dispose();
      ApiService.client.close();
      installClient();

      await tester.pumpWidget(const AgriConnectApp());
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final dashboard = find.byType(switch (role) {
        'farmer' => FarmerDashboardScreen,
        'buyer' => BuyerDashboardScreen,
        _ => AdminMainScreen,
      });
      expect(dashboard, findsOneWidget);
      final reopened = tester.element(dashboard).read<AuthProvider>();
      expect(reopened.role, role);
      expect(reopened.canAccessAdmin, role == 'admin');
      expect(reopened.userId, 17);
      expect(reopened.isGoogleUser, role == 'buyer');
      expect(requests.take(2), ['/api/login/', '/api/session/']);
      if (role == 'farmer') {
        await expectLater(
          ApiService.get('/test-expiry/', auth: true),
          throwsA(isA<ApiException>()),
        );
        await tester.pumpAndSettle();
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(FarmerDashboardScreen), findsNothing);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  const denied = 'Primary administrator access is required.';

  testWidgets('revoked admin session explains the return to login', (
    tester,
  ) async {
    mock((request) async {
      expect(request.url.path, '/api/session/');
      return jsonResponse({'admin_access_denied': true}, 403);
    });
    await TokenStorage.saveTokens('access', 'refresh');
    await tester.pumpWidget(const AgriConnectApp());
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text(denied), findsOneWidget);
    expect(await ApiService.client.hasSession(), isFalse);
  });

  testWidgets(
    'admin role without server approval cannot open protected screens',
    (tester) async {
      final paths = <String>[];
      mock((request) async {
        paths.add(request.url.path);
        if (request.url.path == '/api/session/') {
          return jsonResponse(user('admin')..remove('can_access_admin'));
        }
        return jsonResponse({});
      });
      await TokenStorage.saveTokens('access', 'refresh');
      await tester.pumpWidget(const AgriConnectApp());
      await tester.pumpAndSettle();
      expect(find.byType(AdminMainScreen), findsNothing);
      expect(find.text(denied), findsOneWidget);
      final navigator = Navigator.of(tester.element(find.text(denied)));
      for (final route in [
        '/adminUsers',
        '/adminCrops',
        '/adminAnalytics',
        '/adminProfile',
        '/adminReports',
        '/adminSupport',
      ]) {
        navigator.pushNamed(route);
        await tester.pumpAndSettle();
        expect(find.text(denied), findsOneWidget, reason: route);
        navigator.pop();
        await tester.pumpAndSettle();
      }
      expect(paths, ['/api/session/']);
      await tester.tap(find.text('Back to Login'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(await ApiService.client.hasSession(), isFalse);
    },
  );

  testWidgets('admin API denial hides the dashboard, unrelated 403 does not', (
    tester,
  ) async {
    mock((request) async {
      switch (request.url.path) {
        case '/api/session/':
          return jsonResponse(user('admin'));
        case '/api/orders/':
        case '/api/admin/reports/summary/':
          return jsonResponse({'detail': denied}, 403);
        default:
          return jsonResponse({});
      }
    });
    await TokenStorage.saveTokens('access', 'refresh');
    await tester.pumpWidget(const AgriConnectApp());
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    final auth = tester
        .element(find.byType(AdminMainScreen))
        .read<AuthProvider>();
    for (final endpoint in ['/orders/', '/admin/reports/summary/']) {
      await expectLater(
        ApiService.get(endpoint, auth: true),
        throwsA(isA<ApiException>()),
      );
      await tester.pump();
      expect(auth.canAccessAdmin, endpoint == '/orders/');
    }
    expect(find.byType(AdminMainScreen), findsNothing);
    expect(find.text(denied), findsOneWidget);
    expect(await TokenStorage.getRefreshToken(), 'refresh');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('a non-admin cannot use a mismatched admin flag', () async {
    mock(
      (_) async => jsonResponse({...user('buyer'), 'can_access_admin': true}),
    );
    await TokenStorage.saveTokens('access', 'refresh');
    final auth = AuthProvider();
    addTearDown(auth.dispose);
    expect(await auth.restoreSession(), '/buyerDashboard');
    expect(auth.canAccessAdmin, isFalse);
  });

  test('Google login accepts only an explicit boolean admin grant', () async {
    for (final grant in [true, false, 'true']) {
      mock(
        (_) async => jsonResponse({
          'user': {...user('admin'), 'can_access_admin': grant},
          'tokens': {'access': 'access', 'refresh': 'refresh'},
        }),
      );
      final response = await AuthService().googleLogin(idToken: 'token');
      expect(response.canAccessAdmin, grant == true);
      ApiService.client.close();
      ApiService.client = previousClient;
    }
  });

  testWidgets('first launch still opens language selection', (tester) async {
    mock((_) async => throw StateError('First launch must not query the API'));
    await tester.pumpWidget(const AgriConnectApp());
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byType(LanguageSelectionScreen), findsOneWidget);
  });

  testWidgets(
    'invalid refresh on startup clears stored credentials and opens login',
    (tester) async {
      mock((request) async => jsonResponse({'detail': 'Expired token'}, 401));
      await TokenStorage.saveTokens('expired', 'invalid');
      await tester.pumpWidget(const AgriConnectApp());
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(await TokenStorage.getAccessToken(), isNull);
      expect(await TokenStorage.getRefreshToken(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );

  test('only a forbidden session lookup clears credentials on 403', () async {
    final paths = <String>[];
    mock((request) async {
      paths.add(request.url.path);
      return jsonResponse({'detail': 'Access denied'}, 403);
    });
    await TokenStorage.saveTokens('access', 'refresh');
    final auth = AuthProvider();
    addTearDown(auth.dispose);
    await expectLater(
      ApiService.get('/orders/', auth: true),
      throwsA(isA<ApiException>()),
    );
    expect(await TokenStorage.getRefreshToken(), 'refresh');
    expect(await auth.restoreSession(), '/login');
    expect(await ApiService.client.hasSession(), isFalse);
    expect(paths, ['/api/orders/', '/api/session/']);
  });

  testWidgets(
    'malformed session data allows startup retry without losing tokens',
    (tester) async {
      var lookups = 0;
      mock((request) async {
        if (request.url.path != '/api/session/') return jsonResponse([]);
        expect(request.headers['authorization'], 'Bearer access');
        lookups++;
        if (lookups == 1) return http.Response('unavailable', 200);
        if (lookups == 2) return jsonResponse({});
        return jsonResponse(user('farmer'));
      });
      await TokenStorage.saveTokens('access', 'refresh');
      await tester.pumpWidget(const AgriConnectApp());
      await tester.pumpAndSettle();
      for (var i = 0; i < 2; i++) {
        expect(find.byType(LoginScreen), findsNothing);
        expect(await TokenStorage.getRefreshToken(), 'refresh');
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
      }
      expect(lookups, 3);
      expect(find.byType(FarmerDashboardScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    },
  );

  test('simultaneous JSON and multipart failures share one refresh', () async {
    final originalRequests = Completer<void>();
    final requestBodies = <List<int>>[];
    var rejected = 0;
    var refreshCount = 0;
    mock((request) async {
      if (request.url.path == '/api/token/refresh/') {
        refreshCount++;
        expect(request.headers['authorization'], isNull);
        expect(jsonDecode(request.body), {'refresh': 'refresh'});
        await originalRequests.future;
        return jsonResponse({'access': 'renewed'});
      }
      if (request.method == 'PUT') {
        requestBodies.add(request.bodyBytes);
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data'),
        );
      }
      if (request.headers['authorization'] == 'Bearer expired') {
        if (++rejected == 3) originalRequests.complete();
        return jsonResponse({}, 401);
      }
      expect(request.headers['authorization'], 'Bearer renewed');
      return request.method == 'PUT'
          ? jsonResponse(user('buyer'))
          : jsonResponse([]);
    });
    await TokenStorage.saveTokens('expired', 'refresh');
    await Future.wait<Object?>([
      ApiService.get('/orders/', auth: true),
      ChatService.fetchConversations(),
      ProfileService.updateProfile(fullName: 'Test', phone: '', address: ''),
    ]);
    expect(refreshCount, 1);
    expect(requestBodies, hasLength(2));
    expect(requestBodies.last, requestBodies.first);
    expect(await TokenStorage.getAccessToken(), 'renewed');
    expect(await TokenStorage.getRefreshToken(), 'refresh');
  });

  test('a rejected retry expires the active session once', () async {
    var refreshed = 0;
    var redirects = 0;
    mock((request) async {
      if (request.url.path == '/api/session/') {
        return jsonResponse(user('farmer'));
      }
      if (request.url.path == '/api/token/refresh/') {
        refreshed++;
        return jsonResponse({'access': 'renewed'});
      }
      return jsonResponse({}, 401);
    });
    await TokenStorage.saveTokens('expired', 'refresh');
    final auth = AuthProvider(onSessionExpired: () => redirects++);
    addTearDown(auth.dispose);
    await auth.restoreSession();
    await expectLater(
      ApiService.get('/orders/', auth: true),
      throwsA(isA<ApiException>()),
    );
    expect(refreshed, 1);
    expect(redirects, 1);
    expect(auth.role, isEmpty);
    expect(await TokenStorage.getAccessToken(), isNull);
    expect(await TokenStorage.getRefreshToken(), isNull);
  });

  test('public requests never attach tokens or trigger refresh', () async {
    var sent = 0;
    mock((request) async {
      sent++;
      expect(request.headers['authorization'], isNull);
      return jsonResponse({}, request.url.path == '/api/weather/' ? 200 : 401);
    });
    await TokenStorage.saveTokens('access', 'refresh');
    expect(await ApiService.get('/weather/'), {});
    await expectLater(
      ApiService.post('/login/', {}),
      throwsA(isA<ApiException>()),
    );
    expect(sent, 2);
    expect(await TokenStorage.getRefreshToken(), 'refresh');
  });

  test('a delayed refresh cannot restore credentials after logout', () async {
    final entered = Completer<void>();
    final reply = Completer<http.Response>();
    mock((request) async {
      if (request.url.path == '/api/token/refresh/') {
        entered.complete();
        return reply.future;
      }
      if (request.url.path == '/api/logout/') return jsonResponse({});
      return jsonResponse({}, 401);
    });
    await TokenStorage.saveTokens('expired', 'refresh');
    final pending = expectLater(
      ApiService.get('/orders/', auth: true),
      throwsA(isA<ApiException>()),
    );
    await entered.future;
    expect(await ApiService.client.logout(), isTrue);
    reply.complete(jsonResponse({'access': 'late-access'}));
    await pending;
    expect(await TokenStorage.getAccessToken(), isNull);
    expect(await TokenStorage.getRefreshToken(), isNull);
  });

  test(
    'an unavailable refresh endpoint preserves the session for retry',
    () async {
      var unavailable = true;
      mock((request) async {
        if (request.url.path == '/api/token/refresh/') {
          if (unavailable) throw http.ClientException('offline');
          return jsonResponse({'access': 'renewed'});
        }
        return request.headers['authorization'] == 'Bearer renewed'
            ? jsonResponse(user('buyer'))
            : jsonResponse({}, 401);
      });
      await TokenStorage.saveTokens('expired', 'refresh');
      final auth = AuthProvider();
      addTearDown(auth.dispose);
      await expectLater(
        auth.restoreSession(),
        throwsA(isA<http.ClientException>()),
      );
      expect(await TokenStorage.getRefreshToken(), 'refresh');
      unavailable = false;
      expect(await auth.restoreSession(), '/buyerDashboard');
    },
  );

  for (final offline in [false, true]) {
    test(
      'logout clears the session and attempts revocation (offline: $offline)',
      () async {
        var revocations = 0;
        var offlineNotices = 0;
        mock((request) async {
          if (request.url.path == '/api/session/') {
            return jsonResponse(user('farmer'));
          }
          expect(request.url.path, '/api/logout/');
          expect(jsonDecode(request.body), {'refresh': 'refresh'});
          expect(await TokenStorage.getAccessToken(), isNull);
          expect(await TokenStorage.getRefreshToken(), isNull);
          revocations++;
          if (offline) throw http.ClientException('offline');
          return jsonResponse({});
        });
        await TokenStorage.saveTokens('access', 'refresh');
        final auth = AuthProvider(onOfflineLogout: () => offlineNotices++);
        addTearDown(auth.dispose);
        await auth.restoreSession();
        await auth.logout();
        expect(revocations, 1);
        expect(offlineNotices, offline ? 1 : 0);
        expect(auth.role, isEmpty);
        expect(await auth.restoreSession(), isNull);
      },
    );
  }
}
