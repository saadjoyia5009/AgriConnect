import 'dart:convert';

import 'package:agriconnect/app.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/admin/admin_main_screen.dart';
import 'package:agriconnect/screens/admin/admin_reports_screen.dart';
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

  setUp(() {
    original = ApiService.client;
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({'access_token': 'admin-token'});
  });
  tearDown(() {
    ApiService.client.close();
    ApiService.client = original;
  });

  for (final authorized in [true, false]) {
    testWidgets(
      'reports remain honest across navigation with admin approval $authorized',
      (tester) async {
        final requests = <String>[];
        ApiService.client = SessionClient(
          MockClient((request) async {
            requests.add(request.url.path);
            expect(request.method, 'GET');
            expect(request.headers['authorization'], 'Bearer admin-token');
            if (request.url.path == '/api/session/') {
              return http.Response(
                jsonEncode({
                  'id': 1,
                  'role': 'admin',
                  'can_access_admin': authorized,
                }),
                200,
              );
            }
            return http.Response('{}', 200);
          }),
        );
        await tester.pumpWidget(const AgriConnectApp());
        await tester.pumpAndSettle();
        final entry = authorized
            ? find.byType(AdminMainScreen)
            : find.text('Primary administrator access is required.');
        final navigator = Navigator.of(tester.element(entry));
        requests.clear();
        for (var visit = 0; visit < 2; visit++) {
          navigator.pushNamed('/adminReports');
          await tester.pumpAndSettle();
          if (authorized) {
            expect(find.byType(AdminReportsScreen), findsOneWidget);
            expect(
              find.text('Moderation reports are unavailable'),
              findsOneWidget,
            );
            for (final label in [
              'Fake Crop Listing',
              'Spam User',
              'Wrong Crop Details',
              'No reports found',
              'Pending',
              'Reviewed',
              'Resolved',
            ]) {
              expect(find.text(label), findsNothing);
            }
            expect(find.byType(PopupMenuButton<String>), findsNothing);
            expect(find.byType(CircularProgressIndicator), findsNothing);
            if (visit == 1) {
              final lang = tester
                  .element(find.byType(AdminReportsScreen))
                  .read<LanguageProvider>();
              await lang.changeLanguage('ur');
              await tester.pumpAndSettle();
              expect(
                find.text(lang.t('moderationReportsUnavailable')),
                findsOneWidget,
              );
            }
          } else {
            expect(find.byType(AdminReportsScreen), findsNothing);
            expect(
              find.text('Primary administrator access is required.'),
              findsOneWidget,
            );
          }
          navigator.pop();
          await tester.pumpAndSettle();
        }
        // An unavailable moderation workflow must neither fetch unrelated records
        // nor send status updates.
        expect(requests, isEmpty);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      },
    );
  }
}
