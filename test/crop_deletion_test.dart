import 'dart:convert';

import 'package:agriconnect/providers/crop_provider.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/screens/farmer/my_crops_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/widgets/my_crops/my_crop_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const blockedMessage =
    'This crop cannot be deleted because it has inquiry or order history.';
const failureMessage = 'Unable to delete this crop. Please try again.';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient original;
  late Future<http.Response> Function() delete;
  late int deleteCount;
  late int dashboardLoads;
  setUp(() {
    original = ApiService.client;
    FlutterSecureStorage.setMockInitialValues({'access_token': 'test-access'});
    SharedPreferences.setMockInitialValues({});
    deleteCount = 0;
    dashboardLoads = 0;
  });
  tearDown(() {
    ApiService.client.close();
    ApiService.client = original;
  });

  void install() {
    ApiService.client = SessionClient(
      MockClient((request) async {
        expect(request.headers['authorization'], 'Bearer test-access');
        if (request.method == 'DELETE') {
          expect(request.url.path, '/api/crops/8/');
          deleteCount++;
          return delete();
        }
        expect(request.method, 'GET');
        if (request.url.path == '/api/farmer/dashboard-stats/') {
          dashboardLoads++;
          return http.Response('{}', 200);
        }
        expect(request.url.path, '/api/crops/');
        return http.Response(
          jsonEncode([
            {
              'id': 8,
              'name': 'Wheat',
              'quantity': '12.50',
              'price_per_unit': '45.00',
              'status': 'active',
              'unit': 'kg',
            },
          ]),
          200,
        );
      }),
    );
  }

  testWidgets(
    'blocked delete shows a clear message, retains crop and permits retry',
    (tester) async {
      install();
      // Actual crops/views.py destroy response for linked inquiries or orders.
      delete = () async => http.Response(
        jsonEncode({
          'error':
              'Crop cannot be deleted because inquiry or order history exists.',
        }),
        409,
      );
      final provider = CropProvider();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: provider),
            ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ],
          child: const MaterialApp(home: MyCropsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      final remove = find.byIcon(Icons.delete_outline_rounded);
      await tester.ensureVisible(remove);
      await tester.tap(remove);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
      await tester.pumpAndSettle();
      expect(deleteCount, 0);

      Future<void> confirm() async {
        await tester.tap(remove);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
        await tester.pumpAndSettle();
      }

      await confirm();
      final snack = find.descendant(
        of: find.byType(SnackBar),
        matching: find.byType(Text),
      );
      expect(tester.widget<Text>(snack).data, blockedMessage);
      expect(provider.allCrops.single.id, '8');
      expect(provider.isLoading, isFalse);
      expect(find.byType(MyCropCard), findsOneWidget);
      expect(dashboardLoads, 1);
      expect(deleteCount, 1);

      ScaffoldMessenger.of(
        tester.element(find.byType(MyCropsScreen)),
      ).removeCurrentSnackBar();
      await tester.pumpAndSettle();
      delete = () async => http.Response('', 204);
      await confirm();
      expect(provider.allCrops, isEmpty);
      expect(provider.errorMessage, isNull);
      expect(find.byType(MyCropCard), findsNothing);
      expect(deleteCount, 2);
      expect(dashboardLoads, 2);
      await tester.pumpWidget(const SizedBox());
      provider.dispose();
    },
  );

  test(
    'server and network failures never expose raw response or exception details',
    () async {
      install();
      final provider = CropProvider();
      await provider.fetchCrops();
      for (final fail in <Future<http.Response> Function()>[
        () async => http.Response('<html>Internal server error</html>', 500),
        () async => http.Response('{"detail":"Not found."}', 404),
        () async => http.Response('not-json', 403),
        () async =>
            throw http.ClientException('Socket failure at private-host'),
      ]) {
        delete = fail;
        expect(await provider.deleteCrop('8'), isFalse);
        expect(provider.errorMessage, failureMessage);
        expect(provider.allCrops.single.id, '8');
        expect(provider.isLoading, isFalse);
      }
      expect(dashboardLoads, 1);
      provider.dispose();
    },
  );

  test(
    '200 deletion still removes the crop and refreshes the dashboard',
    () async {
      install();
      delete = () async => http.Response('{}', 200);
      final provider = CropProvider();
      await provider.fetchCrops();
      expect(await provider.deleteCrop('8'), isTrue);
      expect(provider.allCrops, isEmpty);
      expect(provider.errorMessage, isNull);
      expect(dashboardLoads, 2);
      provider.dispose();
    },
  );
}
