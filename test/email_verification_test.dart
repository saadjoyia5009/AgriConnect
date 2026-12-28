import 'dart:convert';

import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/auth/login_screen.dart';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;
  late List<String> paths;
  bool duplicateSignup = false;

  void installMockClient() {
    original = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    paths = [];
    ApiService.client = SessionClient(
      MockClient((request) async {
        final body = jsonDecode(request.body);
        expect(body['email'], 'farmer@example.com');
        expect(request.headers['authorization'], isNull);
        paths.add(request.url.path);
        switch (request.url.path) {
          case '/api/register/':
            if (duplicateSignup) {
              return http.Response(
                '{"email":"This email is unavailable. Try logging in."}',
                400,
              );
            }
            return http.Response(
              jsonEncode({
                'requires_email_verification': true,
                'verification_email_sent': true,
                'otp': '987654',
              }),
              201,
            );
          case '/api/login/':
            return http.Response('{"requires_email_verification":true}', 403);
          case '/api/resend-email-otp/':
            return http.Response('{"message":"987654"}', 200);
          case '/api/verify-email-otp/':
            expect(body['otp'], '012345');
            return http.Response('{"message":"Verified"}', 200);
          default:
            fail('Unexpected request');
        }
      }),
    );
  }

  tearDown(() {
    ApiService.client.close();
    ApiService.client = original;
  });

  Future<void> show(WidgetTester tester, Widget screen) async {
    // Create the session storage queue in the widget test's fake async zone.
    installMockClient();
    tester.view.physicalSize = const Size(480, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ChangeNotifierProvider(create: (_) => AuthProvider()),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'duplicate signup stays on signup and displays the server error',
    (tester) async {
      duplicateSignup = true;
      addTearDown(() => duplicateSignup = false);
      await show(tester, const SignupScreen());
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Farmer');
      await tester.enterText(fields.at(1), ' Farmer@Example.com ');
      await tester.enterText(fields.at(2), '12345');
      await tester.enterText(fields.at(3), 'sample-password');
      await tester.tap(find.byIcon(Icons.location_city));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.location_on_outlined).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(
        find.text('This email is unavailable. Try logging in.'),
        findsOneWidget,
      );
      expect(find.byType(SignupScreen), findsOneWidget);
      expect(find.byType(VerifyEmailOtpScreen), findsNothing);
      expect(paths, ['/api/register/']);
      expect(await ApiService.client.hasSession(), isFalse);
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull,
      );
    },
  );

  testWidgets(
    'signup, resend and verification return to login without a session',
    (tester) async {
      await show(tester, const SignupScreen());
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Farmer');
      await tester.enterText(fields.at(1), 'Farmer@Example.com');
      await tester.enterText(fields.at(2), '12345');
      await tester.enterText(fields.at(3), 'sample-password');
      await tester.tap(find.byIcon(Icons.location_city));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.location_on_outlined).first);
      await tester.pumpAndSettle();
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.byType(VerifyEmailOtpScreen), findsOneWidget);
      expect(find.text('farmer@example.com'), findsOneWidget);
      await tester.tap(find.text('Resend'));
      await tester.pumpAndSettle();
      expect(find.textContaining('987654'), findsNothing);
      for (var i = 0; i < 6; i++) {
        await tester.enterText(fields.at(i), '012345'[i]);
      }
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(paths, [
        '/api/register/',
        '/api/resend-email-otp/',
        '/api/verify-email-otp/',
      ]);
      expect(await ApiService.client.hasSession(), isFalse);
    },
  );

  testWidgets('pending password login resumes verification without tokens', (
    tester,
  ) async {
    await show(tester, const LoginScreen());
    await tester.enterText(find.byType(TextField).first, 'Farmer@Example.com');
    await tester.enterText(find.byType(TextField).last, 'sample-password');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.byType(VerifyEmailOtpScreen), findsOneWidget);
    expect(paths, ['/api/login/']);
    expect(await ApiService.client.hasSession(), isFalse);
  });
}
