import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/auth/forgot_password_screen.dart';
import 'package:agriconnect/screens/auth/otp_verification_screen.dart';
import 'package:agriconnect/screens/auth/reset_password_screen.dart';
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

const email = 'farmer@example.com';
const token = 'opaque-reset-grant';
const password = '  New-valid-password-37!  ';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;
  late AuthProvider auth;
  late DateTime now;
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) handler;
  var disposed = false;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    original = ApiService.client;
    requests = [];
    now = DateTime.utc(2026, 12, 30);
    disposed = false;
    handler = (request) async => http.Response(
      request.url.path.endsWith('/verify-reset-otp/')
          ? jsonEncode({
              'message': 'OTP verified successfully',
              'reset_token': token,
            })
          : '{}',
      200,
    );
    ApiService.client = SessionClient(
      MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
    );
    auth = AuthProvider(resetClock: () => now);
  });

  tearDown(() {
    if (!disposed) auth.dispose();
    ApiService.client.close();
    ApiService.client = original;
  });

  Future<void> verified() async {
    expect(await auth.forgotPassword(email: ' Farmer@Example.com '), isTrue);
    expect(await auth.verifyOtp(otp: '012345'), isTrue);
    expect(auth.canResetPassword, isTrue);
  }

  Future<bool> reset() =>
      auth.resetPassword(newPassword: password, confirmPassword: password);

  test(
    'reset sends only email, grant and exact password; never stores auth tokens',
    () async {
      await verified();
      expect(await reset(), isTrue);
      expect(requests.map((request) => request.url.path), [
        '/api/forgot-password/',
        '/api/verify-reset-otp/',
        '/api/reset-password/',
      ]);
      expect(jsonDecode(requests[1].body), {'email': email, 'otp': '012345'});
      expect(jsonDecode(requests[2].body), {
        'email': email,
        'reset_token': token,
        'new_password': password,
      });
      for (final request in requests) {
        expect(request.headers['authorization'], isNull);
      }
      expect(auth.resetEmail, isEmpty);
      expect(auth.canResetPassword, isFalse);
      expect(await ApiService.client.hasSession(), isFalse);
      expect(await const FlutterSecureStorage().readAll(), isEmpty);
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
      expect(await reset(), isFalse);
      expect(requests.length, 3);
    },
  );

  for (final value in [null, '', '   ', 42, <String, dynamic>{}]) {
    test(
      'verification without a usable string token does not authorize reset: $value',
      () async {
        handler = (request) async => http.Response(
          jsonEncode(
            request.url.path.endsWith('/verify-reset-otp/')
                ? {'reset_token': value}
                : {},
          ),
          200,
        );
        expect(await auth.forgotPassword(email: email), isTrue);
        expect(await auth.verifyOtp(otp: '012345'), isFalse);
        expect(auth.canResetPassword, isFalse);
        expect(auth.resetNeedsNewCode, isTrue);
        expect(await reset(), isFalse);
        expect(requests.length, 2);
      },
    );
  }

  test(
    'Django password validation is shown and preserves token for correction',
    () async {
      await verified();
      handler = (_) async => http.Response(
        jsonEncode({
          'new_password': [
            'This password is too common.',
            'Choose a less predictable password.',
          ],
        }),
        400,
      );
      expect(await reset(), isFalse);
      expect(
        auth.errorMessage,
        'This password is too common.\nChoose a less predictable password.',
      );
      expect(auth.canResetPassword, isTrue);
      handler = (_) async => http.Response('{}', 200);
      expect(await reset(), isTrue);
      expect(jsonDecode(requests.last.body)['reset_token'], token);
    },
  );

  test('confirmation remains local and spaces are compared exactly', () async {
    await verified();
    expect(
      await auth.resetPassword(
        newPassword: password,
        confirmPassword: password.trim(),
      ),
      isFalse,
    );
    expect(auth.errorMessage, 'Passwords do not match.');
    expect(requests.length, 2);
    expect(auth.canResetPassword, isTrue);
  });

  test(
    'invalid or expired server token clears grant and requires a fresh code',
    () async {
      await verified();
      handler = (_) async =>
          http.Response('{"error":"Invalid or expired reset token."}', 400);
      expect(await reset(), isFalse);
      expect(auth.errorMessage, 'Invalid or expired reset token.');
      expect(auth.canResetPassword, isFalse);
      expect(auth.resetNeedsNewCode, isTrue);
      expect(await reset(), isFalse);
      expect(requests.length, 3);
    },
  );

  test('local ten-minute expiry prevents sending an expired grant', () async {
    await verified();
    now = now.add(const Duration(minutes: 10));
    expect(auth.canResetPassword, isFalse);
    expect(await reset(), isFalse);
    expect(auth.resetNeedsNewCode, isTrue);
    expect(requests.length, 2);
  });

  test(
    'resend invalidates grant and keeps confirmation out of API requests',
    () async {
      await verified();
      now = now.add(const Duration(seconds: 60));
      expect(await auth.forgotPassword(email: email), isTrue);
      expect(auth.canResetPassword, isFalse);
      expect(await reset(), isFalse);
      expect(requests.length, 3);
    },
  );

  test(
    '60-second send cooldown blocks duplicates but allows OTP verification',
    () async {
      expect(await auth.forgotPassword(email: email), isTrue);
      expect(auth.resetRequestWaitSeconds(email.toUpperCase()), 60);
      expect(await auth.forgotPassword(email: email), isFalse);
      expect(requests.length, 1);
      expect(await auth.verifyOtp(otp: '012345'), isTrue);
      now = now.add(const Duration(seconds: 59));
      expect(auth.resetRequestWaitSeconds(email), 1);
      now = now.add(const Duration(seconds: 1));
      expect(await auth.forgotPassword(email: email), isTrue);
    },
  );

  test(
    '429 Retry-After controls sending; does not invent a wait without header',
    () async {
      handler = (_) async => http.Response(
        '{"error":"rate limit"}',
        429,
        headers: {'retry-after': '3600'},
      );
      expect(await auth.forgotPassword(email: email), isFalse);
      expect(auth.resetRequestWaitSeconds(email), 3600);
      expect(
        auth.errorMessage,
        'Please wait 3600 seconds before trying again.',
      );
      expect(await auth.forgotPassword(email: email), isFalse);
      expect(requests.length, 1);
      now = now.add(const Duration(hours: 1));
      handler = (_) async => http.Response('Too Many Requests', 429);
      expect(await auth.forgotPassword(email: email), isFalse);
      expect(auth.resetRequestWaitSeconds(email), 0);
      expect(
        auth.errorMessage,
        'Too many reset attempts. Please try again later.',
      );
    },
  );

  test(
    'verification throttle shares reset action wait without extending token TTL',
    () async {
      await auth.forgotPassword(email: email);
      handler = (_) async => http.Response(
        '{"error":"Too many attempts."}',
        429,
        headers: {'retry-after': '45'},
      );
      expect(await auth.verifyOtp(otp: '012345'), isFalse);
      expect(auth.resetActionWaitSeconds, 45);
      expect(await auth.verifyOtp(otp: '012345'), isFalse);
      expect(requests.length, 2);
      now = now.add(const Duration(seconds: 45));
      handler = (_) async =>
          http.Response(jsonEncode({'reset_token': token}), 200);
      expect(await auth.verifyOtp(otp: '012345'), isTrue);
      handler = (_) async =>
          http.Response('{}', 429, headers: {'retry-after': '30'});
      expect(await reset(), isFalse);
      expect(auth.canResetPassword, isTrue);
      expect(await reset(), isFalse);
      expect(requests.length, 4);
      now = now.add(const Duration(seconds: 30));
      handler = (_) async => http.Response('{}', 200);
      expect(await reset(), isTrue);
    },
  );

  test(
    'verification and reset guard double submissions while requests are pending',
    () async {
      await auth.forgotPassword(email: email);
      final verification = Completer<http.Response>();
      handler = (_) => verification.future;
      final first = auth.verifyOtp(otp: '012345');
      expect(await auth.verifyOtp(otp: '012345'), isFalse);
      verification.complete(
        http.Response(jsonEncode({'reset_token': token}), 200),
      );
      expect(await first, isTrue);
      final completion = Completer<http.Response>();
      handler = (_) => completion.future;
      final second = reset();
      expect(await reset(), isFalse);
      completion.complete(http.Response('{}', 200));
      expect(await second, isTrue);
      expect(requests.length, 3);
    },
  );

  test('abandoning flow drops an in-flight token response', () async {
    await auth.forgotPassword(email: email);
    final completion = Completer<http.Response>();
    handler = (_) => completion.future;
    final pending = auth.verifyOtp(otp: '012345');
    auth.clearPasswordReset();
    completion.complete(http.Response(jsonEncode({'reset_token': token}), 200));
    expect(await pending, isFalse);
    expect(auth.canResetPassword, isFalse);
    expect(auth.resetEmail, isEmpty);
    expect(auth.isLoading, isFalse);
  });

  test(
    'disposing provider during verification cannot restore a grant or notify',
    () async {
      await auth.forgotPassword(email: email);
      final completion = Completer<http.Response>();
      handler = (_) => completion.future;
      final pending = auth.verifyOtp(otp: '012345');
      auth.dispose();
      disposed = true;
      completion.complete(
        http.Response(jsonEncode({'reset_token': token}), 200),
      );
      expect(await pending, isFalse);
      expect(auth.canResetPassword, isFalse);
    },
  );

  test(
    'reset flow does not mutate an unrelated stored login session',
    () async {
      await ApiService.client.saveSession(
        'existing-access',
        'existing-refresh',
      );
      await verified();
      expect(await reset(), isTrue);
      final stored = await const FlutterSecureStorage().readAll();
      expect(
        stored.values,
        containsAll(['existing-access', 'existing-refresh']),
      );
      expect(stored.values, isNot(contains(token)));
    },
  );

  test('network/server failures reveal no raw details or token', () async {
    await verified();
    handler = (_) async =>
        http.Response('<html>secret upstream host</html>', 502);
    expect(await reset(), isFalse);
    expect(auth.errorMessage, isNot(contains('secret upstream host')));
    expect(auth.errorMessage, isNot(contains(token)));
    handler = (_) async =>
        throw http.ClientException('private transport details');
    expect(await reset(), isFalse);
    expect(auth.errorMessage, isNot(contains('private transport details')));
    expect(auth.canResetPassword, isTrue);
  });

  Future<void> showFlow(WidgetTester tester) async {
    // Drive deadlines from the widget test's elapsed time.
    auth.dispose();
    auth = AuthProvider(resetClock: tester.binding.clock.now);
    tester.view.physicalSize = const Size(480, 1400);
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
    await tester.enterText(find.byType(TextField).first, email);
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
    expect(find.byType(OtpVerificationScreen), findsOneWidget);
  }

  Future<void> enterCode(WidgetTester tester) async {
    for (var index = 0; index < 6; index++) {
      await tester.enterText(find.byType(TextField).at(index), '012345'[index]);
    }
    await tester.tap(find.byType(ElevatedButton));
    await tester.pumpAndSettle();
  }

  testWidgets('resend countdown disables control until 60 seconds elapsed', (
    tester,
  ) async {
    await showFlow(tester);
    final resend = find.byType(TextButton).last;
    expect(tester.widget<TextButton>(resend).onPressed, isNull);
    expect(find.textContaining('Retry in '), findsOneWidget);
    await tester.pump(const Duration(seconds: 61));
    expect(tester.widget<TextButton>(resend).onPressed, isNotNull);
    expect(requests.length, 1);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('missing token stays on OTP screen with a new-code instruction', (
    tester,
  ) async {
    await showFlow(tester);
    handler = (_) async =>
        http.Response('{"message":"OTP verified successfully"}', 200);
    await enterCode(tester);
    expect(find.byType(ResetPasswordScreen), findsNothing);
    expect(
      find.text(
        'Verification could not be confirmed. Please request a new code.',
      ),
      findsOneWidget,
    );
    expect(auth.canResetPassword, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'password validation is visible, token error offers return to request form',
    (tester) async {
      await showFlow(tester);
      await enterCode(tester);
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(0), password);
      await tester.enterText(find.byType(TextField).at(1), password);
      handler = (_) async => http.Response(
        '{"new_password":["This password is too common."]}',
        400,
      );
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(find.text('This password is too common.'), findsOneWidget);
      expect(auth.canResetPassword, isTrue);
      expect(jsonDecode(requests.last.body)['new_password'], password);
      handler = (_) async =>
          http.Response('{"error":"Invalid or expired reset token."}', 400);
      await tester.tap(find.byType(ElevatedButton));
      await tester.pumpAndSettle();
      expect(auth.canResetPassword, isFalse);
      await tester.tap(
        find.widgetWithText(TextButton, 'Request a new reset code'),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.byType(ResetPasswordScreen), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test(
    'ApiException retains Retry-After without changing existing message parsing',
    () {
      expect(
        () => ApiService.handleResponse(
          http.Response(
            '{"detail":"Request was throttled."}',
            429,
            headers: {'retry-after': '45'},
          ),
        ),
        throwsA(
          isA<ApiException>()
              .having((error) => error.retryAfterSeconds, 'retry seconds', 45)
              .having(
                (error) => error.message,
                'message',
                'Request was throttled. Please try again in 45 seconds.',
              ),
        ),
      );
    },
  );

  test(
    'reset service returns field validation without generic replacement',
    () async {
      handler = (_) async =>
          http.Response('{"email":["Enter a valid email address."]}', 400);
      final response = await AuthService().forgotPassword(email: 'invalid');
      expect(response.success, isFalse);
      expect(response.message, 'Enter a valid email address.');
    },
  );
}
