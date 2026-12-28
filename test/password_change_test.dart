import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/providers/auth_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/utils/token_storage.dart';
import 'package:agriconnect/widgets/auth/change_password_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient previous;
  setUp(() {
    previous = ApiService.client;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({
      'access_token': 'access',
      'refresh_token': 'refresh',
    });
  });
  tearDown(() {
    ApiService.client.close();
    ApiService.client = previous;
  });

  testWidgets(
    'validates input, rejects duplicates, and clears the session only after success',
    (tester) async {
      final response = Completer<http.Response>();
      var calls = 0;
      ApiService.client = SessionClient(
        MockClient((request) async {
          expect(request.url.path, '/api/change-password/');
          expect(request.headers['authorization'], 'Bearer access');
          expect(jsonDecode(request.body), {
            'current_password': ' old password ',
            'new_password': ' new password ',
          });
          calls++;
          return response.future;
        }),
      );
      final auth = AuthProvider();
      addTearDown(auth.dispose);
      bool? changed;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: auth),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    changed = await showDialog<bool>(
                      context: context,
                      barrierDismissible: false,
                      builder: (_) => const ChangePasswordDialog(),
                    );
                  },
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), ' old password ');
      await tester.enterText(fields.at(1), ' new password ');
      await tester.enterText(fields.at(2), 'different');
      await tester.tap(find.text('Update'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.enterText(fields.at(2), ' new password ');
      await tester.tap(find.text('Update'));
      await tester.pump();
      expect(calls, 1);
      expect(auth.isChangingPassword, isTrue);
      expect(
        await auth.changePassword(currentPassword: 'old', newPassword: 'new'),
        isFalse,
      );
      expect(await TokenStorage.getRefreshToken(), 'refresh');
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNull,
      );
      response.complete(http.Response('{"message":"Changed"}', 200));
      await tester.pumpAndSettle();
      expect(changed, isTrue);
      expect(find.byType(ChangePasswordDialog), findsNothing);
      expect(await ApiService.client.hasSession(), isFalse);
      expect(auth.isChangingPassword, isFalse);
      expect(calls, 1);
    },
  );

  test(
    'backend validation and network failures preserve credentials and allow retry',
    () async {
      var calls = 0;
      ApiService.client = SessionClient(
        MockClient((_) async {
          if (++calls == 1) {
            return http.Response(
              '{"new_password":["This password is too common."]}',
              400,
            );
          }
          throw http.ClientException('offline');
        }),
      );
      final auth = AuthProvider();
      addTearDown(auth.dispose);
      for (var i = 0; i < 2; i++) {
        expect(
          await auth.changePassword(currentPassword: 'old', newPassword: 'new'),
          isFalse,
        );
        expect(auth.isChangingPassword, isFalse);
        expect(await TokenStorage.getRefreshToken(), 'refresh');
        expect(
          auth.passwordChangeError,
          contains(i == 0 ? 'too common' : 'Could not confirm'),
        );
      }
      expect(calls, 2);
    },
  );
}
