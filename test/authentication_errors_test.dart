import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/auth/login_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/auth_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;

  setUp(() {
    original = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    ApiService.client.close();
    ApiService.client = original;
  });

  final errors = <String, (int, Object, Map<String, String>, String)>{
    'invalid credentials': (
      401,
      {'error': 'Invalid email or password'},
      {},
      'Invalid email or password',
    ),
    'Render throttle': (
      429,
      'Too Many Requests',
      {},
      'Too many requests. Please wait a few minutes and try again.',
    ),
    'Django throttle': (
      429,
      {'detail': 'Request was throttled.'},
      {'retry-after': '45'},
      'Request was throttled. Please try again in 45 seconds.',
    ),
    'validation errors': (
      400,
      {
        'email': ['Enter a valid email address.'],
        'password': ['This field is required.'],
      },
      {},
      'Email: Enter a valid email address.\nPassword: This field is required.',
    ),
    'proxy HTML': (
      502,
      '<html>internal upstream details</html>',
      {},
      'Unable to complete the request. Please try again later.',
    ),
  };

  for (final entry in errors.entries) {
    testWidgets(
      'login ${entry.key}: readable error and one request per submission',
      (tester) async {
        tester.view.physicalSize = const Size(480, 1300);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        var requests = 0;
        final pending = Completer<http.Response>();
        ApiService.client = SessionClient(
          MockClient((request) {
            requests++;
            expect(request.url.path, '/api/login/');
            expect(request.headers['authorization'], isNull);
            expect(jsonDecode(request.body), {
              'email': 'farmer@example.com',
              'password': '  exact-password  ',
            });
            return pending.future;
          }),
        );
        final auth = AuthProvider();
        addTearDown(auth.dispose);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ],
            child: const MaterialApp(home: LoginScreen()),
          ),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byType(TextField).at(0),
          ' Farmer@Example.com ',
        );
        await tester.enterText(
          find.byType(TextField).at(1),
          '  exact-password  ',
        );
        await tester.tap(find.byType(ElevatedButton));
        await tester.tap(find.byType(ElevatedButton));
        await tester.pump();
        expect(requests, 1);
        expect(auth.isLoading, isTrue);
        expect(
          tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
          isNull,
        );
        // Provider guard also protects calls from another auth entry point.
        expect(
          await auth.login(email: 'other@example.com', password: 'ignored'),
          isFalse,
        );
        expect(await auth.loginWithGoogle(), isFalse);
        expect(
          await auth.signup(
            name: 'Other',
            email: 'other@example.com',
            phone: '',
            password: 'ignored',
            address: '',
          ),
          isFalse,
        );
        expect(auth.isLoading, isTrue);
        final (status, body, headers, message) = entry.value;
        pending.complete(
          http.Response(
            body is String ? body : jsonEncode(body),
            status,
            headers: headers,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(message), findsOneWidget);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(auth.isLoading, isFalse);
        expect(auth.userId, isNull);
        expect(await ApiService.client.hasSession(), isFalse);
        expect(requests, 1); // No refresh/retry triggered for public login 401.
        expect(
          tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
          isNotNull,
        );
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  test('login transport exceptions do not expose internal details', () async {
    ApiService.client = SessionClient(
      MockClient(
        (_) async => throw http.ClientException('secret internal host'),
      ),
    );
    final response = await AuthService().login(
      email: 'test@example.com',
      password: 'password',
    );
    expect(response.success, isFalse);
    expect(
      response.message,
      'Unable to log in. Check your connection and try again.',
    );
  });

  test(
    'Google role selection and subsequent login retain secure session behavior',
    () async {
      var requests = 0;
      ApiService.client = SessionClient(
        MockClient((request) async {
          requests++;
          expect(request.url.path, '/api/google-login/');
          expect(request.headers['authorization'], isNull);
          final body = jsonDecode(request.body);
          expect(body['id_token'], 'test-google-token');
          if (requests == 1) {
            expect(body.containsKey('role'), isFalse);
            return http.Response('{"needs_role":true}', 200);
          }
          expect(body['role'], 'buyer');
          return http.Response(
            jsonEncode({
              'tokens': {'access': 'test-access', 'refresh': 'test-refresh'},
              'user': {'id': 5, 'email': 'buyer@example.com', 'role': 'buyer'},
            }),
            200,
          );
        }),
      );
      final service = AuthService();
      expect(
        (await service.googleLogin(idToken: 'test-google-token')).needsRole,
        isTrue,
      );
      expect(await ApiService.client.hasSession(), isFalse);
      final response = await service.googleLogin(
        idToken: 'test-google-token',
        role: 'Buyer',
      );
      expect(response.success, isTrue);
      expect(response.role, 'buyer');
      expect(await ApiService.client.hasSession(), isTrue);
      expect(requests, 2);
    },
  );

  test('Google errors preserve backend message and never retry', () async {
    var requests = 0;
    ApiService.client = SessionClient(
      MockClient((_) async {
        requests++;
        return http.Response('{"error":"Invalid Google ID token"}', 401);
      }),
    );
    final response = await AuthService().googleLogin(idToken: 'test');
    expect(response.success, isFalse);
    expect(response.message, 'Invalid Google ID token');
    expect(requests, 1);
    expect(await ApiService.client.hasSession(), isFalse);
  });
}
