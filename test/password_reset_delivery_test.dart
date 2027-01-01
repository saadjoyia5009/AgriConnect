import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/auth/forgot_password_screen.dart';
import 'package:agriconnect/screens/auth/otp_verification_screen.dart';
import 'package:agriconnect/screens/auth/reset_password_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const acknowledgement =
    'Reset request received. If a code arrives, enter it to continue.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<AuthProvider> show(
    WidgetTester tester,
    Future<http.Response> Function(http.Request) handler,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    final original = ApiService.client;
    ApiService.client = SessionClient(MockClient(handler));
    final auth = AuthProvider(resetClock: tester.binding.clock.now);
    addTearDown(() {
      auth.dispose();
      ApiService.client.close();
      ApiService.client = original;
    });
    tester.view.physicalSize = const Size(480, 1300);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ],
        child: const MaterialApp(home: ForgotPasswordScreen()),
      ),
    );
    await tester.pumpAndSettle();
    return auth;
  }

  Future<void> request(WidgetTester tester) async {
    await tester.enterText(
      find.byType(TextField).first,
      ' Recipient@Example.com ',
    );
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'request and resend use reset endpoint once; verification controls navigation',
    (tester) async {
      final pendingRequest = Completer<http.Response>();
      final pendingResend = Completer<http.Response>();
      var requests = 0;
      var verification = 0;
      final auth = await show(tester, (request) async {
        expect(request.method, 'POST');
        expect(request.headers['authorization'], isNull);
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['email'], 'recipient@example.com');
        if (request.url.path == '/api/forgot-password/') {
          requests++;
          expect(body.keys, ['email']);
          return requests == 1 ? pendingRequest.future : pendingResend.future;
        }
        expect(request.url.path, '/api/verify-reset-otp/');
        expect(body['otp'], '135790');
        verification++;
        return verification == 1
            ? http.Response('{"error":"Invalid or expired reset code."}', 400)
            : http.Response('{"message":"OTP verified successfully","reset_token":"test-reset-token"}', 200);
      });
      await tester.enterText(
        find.byType(TextField).first,
        ' Recipient@Example.com ',
      );
      await tester.tap(find.byType(ElevatedButton));
      await tester.tap(find.byType(ElevatedButton));
      await tester.pump();
      expect(requests, 1);
      expect(auth.isLoading, isTrue);
      expect(find.byType(OtpVerificationScreen), findsNothing);
      pendingRequest.complete(
        http.Response('{"message":"secret-code","otp":"secret-code"}', 200),
      );
      await tester.pumpAndSettle();
      expect(find.byType(OtpVerificationScreen), findsOneWidget);
      expect(find.text('recipient@example.com'), findsOneWidget);
      expect(find.text('secret-code'), findsNothing);
      expect(
        find.text('Password reset instructions sent successfully.'),
        findsNothing,
      );
      expect(find.text(acknowledgement), findsOneWidget);
      expect(
        find.text('Reset codes expire 10 minutes after they are issued.'),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 61));
      await tester.enterText(find.byType(TextField).first, '9');
      final resend = find.widgetWithText(
        TextButton,
        "Didn't receive code? Resend OTP",
      );
      await tester.tap(resend);
      await tester.tap(resend);
      await tester.pump();
      expect(requests, 2);
      expect(tester.widget<TextButton>(resend).onPressed, isNull);
      pendingResend.complete(
        http.Response('{"message":"Generic acknowledgement"}', 200),
      );
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty,
      );
      expect(auth.isLoading, isFalse);
      for (var i = 0; i < 6; i++) {
        await tester.enterText(find.byType(TextField).at(i), '135790'[i]);
      }
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.byType(ResetPasswordScreen), findsNothing);
      expect(auth.isLoading, isFalse);
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      expect(await ApiService.client.hasSession(), isFalse);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final failure in ['503', '429', 'network']) {
    testWidgets('$failure does not claim delivery or navigate; retry works', (
      tester,
    ) async {
      var requests = 0;
      final auth = await show(tester, (request) async {
        expect(request.url.path, '/api/forgot-password/');
        if (++requests > 1) return http.Response('{}', 200);
        if (failure == 'network') {
          throw http.ClientException('private-network-details');
        }
        return http.Response(
          '{"error":"secret-provider-details"}',
          int.parse(failure),
        );
      });
      await request(tester);
      expect(find.byType(OtpVerificationScreen), findsNothing);
      expect(find.textContaining('sent successfully'), findsNothing);
      expect(find.textContaining('secret-provider-details'), findsNothing);
      expect(find.textContaining('private-network-details'), findsNothing);
      expect(auth.isLoading, isFalse);
      expect(
        find.text(
          failure == '429'
              ? 'Too many reset attempts. Please try again later.'
              : 'Unable to request a reset code. Please try again later.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.byType(OtpVerificationScreen), findsOneWidget);
      expect(requests, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  testWidgets('resend failure retains entered code and shows an error', (
    tester,
  ) async {
    var requests = 0;
    final auth = await show(tester, (request) async {
      expect(request.url.path, '/api/forgot-password/');
      return ++requests == 1
          ? http.Response('{}', 200)
          : http.Response('{}', 429);
    });
    await request(tester);
    await tester.pump(const Duration(seconds: 61));
    await tester.enterText(find.byType(TextField).first, '9');
    await tester.tap(
      find.widgetWithText(TextButton, "Didn't receive code? Resend OTP"),
    );
    await tester.pumpAndSettle();
    expect(requests, 2);
    expect(auth.isLoading, isFalse);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).controller!.text,
      '9',
    );
    expect(
      find.text('Too many reset attempts. Please try again later.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('invalid email is rejected before any request', (tester) async {
    var requests = 0;
    await show(tester, (_) async {
      requests++;
      return http.Response('{}', 200);
    });
    await tester.enterText(find.byType(TextField).first, 'not-an-email');
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(requests, 0);
    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(find.byType(OtpVerificationScreen), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
