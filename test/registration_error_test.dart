import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/auth/signup_screen.dart';
import 'package:agriconnect/screens/auth/verify_email_otp_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const duplicateMessage = 'This email is unavailable. Try logging in.';
const networkMessage =
    'Could not confirm account creation. Check your connection and try again. '
    'If your email is now unavailable, try logging in to continue verification.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Both normal duplicate checks and the unique-constraint race return an
  // email error. Keep DRF's string/list shapes compatible without parsing JSON
  // in the screen or performing an account-existence lookup.
  final failures = <String, (Future<http.Response> Function(), String)>{
    'duplicate email string': (
      () async => http.Response(jsonEncode({'email': duplicateMessage}), 400),
      duplicateMessage,
    ),
    'duplicate email list': (
      () async => http.Response(
        jsonEncode({
          'email': [duplicateMessage],
        }),
        400,
      ),
      duplicateMessage,
    ),
    'multiple validation fields': (
      () async => http.Response(
        jsonEncode({
          'email': ['Enter a valid email address.'],
          'password': [
            'This password is too common.',
            'This password is too short.',
          ],
        }),
        400,
      ),
      'Email: Enter a valid email address.\nPassword: This password is too common.\nPassword: This password is too short.',
    ),
    'Render rate limit': (
      () async => http.Response('Too Many Requests', 429),
      'Too many requests. Please wait a few minutes and try again.',
    ),
    'Django retry-after': (
      () async => http.Response(
        '{"detail":"Request was throttled."}',
        429,
        headers: {'retry-after': '60'},
      ),
      'Request was throttled. Please try again in 60 seconds.',
    ),
    'registration conflict': (
      () async => http.Response(
        jsonEncode({
          'error': 'Registration could not be completed. Please try again.',
        }),
        409,
      ),
      'Registration could not be completed. Please try again.',
    ),
    'network failure': (
      () async =>
          throw http.ClientException('Connection reset at internal-host'),
      networkMessage,
    ),
    'unconfirmed success response': (
      () async => http.Response('{}', 200),
      'Email verification is unavailable. Please try again later.',
    ),
  };

  for (final entry in failures.entries) {
    testWidgets(
      '${entry.key} stays on signup and corrected retry opens OTP once',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        SharedPreferences.setMockInitialValues({});
        tester.view.physicalSize = const Size(480, 1300);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final original = ApiService.client;
        final bodies = <Map<String, dynamic>>[];
        final pendingRetry = Completer<http.Response>();
        ApiService.client = SessionClient(
          MockClient((request) async {
            expect(request.method, 'POST');
            expect(request.url.path, '/api/register/');
            expect(request.headers['authorization'], isNull);
            bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
            if (bodies.length == 1) return entry.value.$1();
            expect(bodies.length, 2);
            return pendingRetry.future;
          }),
        );
        addTearDown(() {
          ApiService.client.close();
          ApiService.client = original;
        });
        final auth = AuthProvider();
        addTearDown(auth.dispose);
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider.value(value: auth),
              ChangeNotifierProvider(create: (_) => LanguageProvider()),
            ],
            child: const MaterialApp(home: SignupScreen()),
          ),
        );
        await tester.pumpAndSettle();
        final fields = find.byType(TextField);
        await tester.enterText(fields.at(0), 'Test Farmer');
        await tester.enterText(fields.at(1), ' Existing@Example.com ');
        await tester.enterText(fields.at(2), '12345');
        await tester.enterText(fields.at(3), '  sample-password  ');
        await tester.tap(find.byIcon(Icons.location_city));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.location_on_outlined).first);
        await tester.pumpAndSettle();
        await tester.tap(find.byType(ElevatedButton));
        await tester.pumpAndSettle();

        expect(find.text(entry.value.$2), findsOneWidget);
        expect(find.textContaining('Exception:'), findsNothing);
        expect(find.textContaining('internal-host'), findsNothing);
        expect(find.byType(SignupScreen), findsOneWidget);
        expect(find.byType(VerifyEmailOtpScreen), findsNothing);
        expect(auth.isLoading, isFalse);
        expect(auth.userId, isNull);
        expect(await ApiService.client.hasSession(), isFalse);
        expect(bodies, hasLength(1));
        expect(bodies.first['email'], 'existing@example.com');
        expect(bodies.first['password'], '  sample-password  ');
        expect(bodies.first['password2'], '  sample-password  ');
        expect(
          tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
          isNotNull,
        );

        // Correct only the email. Preserve the rest of the form on failure.
        await tester.enterText(fields.at(1), ' Corrected@Example.com ');
        // Invoke twice before a rebuild disables the button.
        await tester.tap(find.byType(ElevatedButton));
        await tester.tap(find.byType(ElevatedButton));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        expect(auth.isLoading, isTrue);
        expect(auth.errorMessage, isNull);
        expect(find.byType(VerifyEmailOtpScreen), findsNothing);
        expect(
          tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
          isNull,
        );
        await tester.tap(find.byType(ElevatedButton));
        await tester.pump();
        expect(bodies, hasLength(2));
        expect(bodies.last, {
          ...bodies.first,
          'email': 'corrected@example.com',
        });

        pendingRetry.complete(
          http.Response(
            jsonEncode({
              'requires_email_verification': true,
              'verification_email_sent': true,
              'data': {
                'id': 1,
                'email': 'corrected@example.com',
                'role': 'farmer',
              },
            }),
            201,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(VerifyEmailOtpScreen), findsOneWidget);
        expect(find.text('corrected@example.com'), findsOneWidget);
        expect(auth.isLoading, isFalse);
        expect(auth.errorMessage, isNull);
        expect(auth.userId, isNull);
        expect(await ApiService.client.hasSession(), isFalse);
        expect(bodies, hasLength(2));
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
