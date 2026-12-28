import 'dart:convert';

import 'package:agriconnect/app.dart';
import 'package:agriconnect/providers/crop_provider.dart'
    show CropProvider, WeatherAlertModel;
import 'package:agriconnect/screens/auth/login_screen.dart';
import 'package:agriconnect/screens/farmer/farmer_dashboard_screen.dart';
import 'package:agriconnect/screens/farmer/weather_forecast_screen.dart';
import 'package:agriconnect/screens/splash/splash_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/widgets/farmer_dashboard/attention_needed.dart';
import 'package:agriconnect/widgets/farmer_dashboard/farmer_overview.dart';
import 'package:agriconnect/widgets/farmer_dashboard/quick_actions.dart';
import 'package:agriconnect/widgets/farmer_dashboard/weather_today.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response reply(Object data) => http.Response(jsonEncode(data), 200);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final width in [480.0, 1024.0]) {
    testWidgets(
      'weather entry points open forecast and return to dashboard at width $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        FlutterSecureStorage.setMockInitialValues({
          'access_token': 'test-access',
        });
        SharedPreferences.setMockInitialValues({});
        final previous = ApiService.client;
        var sessionLoads = 0;
        var weatherLoads = 0;
        ApiService.client = SessionClient(
          MockClient((request) async {
            expect(request.method, 'GET');
            if (request.url.path == '/api/weather/') {
              weatherLoads++;
              expect(request.headers['authorization'], isNull);
              expect(request.url.queryParameters, {
                'latitude': '30.67',
                'longitude': '73.1',
              });
              return reply({
                'success': true,
                'location': 'Test City, PK',
                'current': {'temperature': 24, 'description': 'clear sky'},
                'forecast': [],
              });
            }
            expect(request.headers['authorization'], 'Bearer test-access');
            switch (request.url.path) {
              case '/api/session/':
                sessionLoads++;
                return reply({
                  'id': 1,
                  'role': 'farmer',
                  'can_access_admin': false,
                });
              case '/api/profile/':
                return reply({
                  'id': 1,
                  'role': 'farmer',
                  'username': 'Test Farmer',
                  'address': '',
                });
              case '/api/farmer/dashboard-stats/':
                return reply({
                  'active_crops': 1,
                  'pending_inquiries': 0,
                  'active_orders': 0,
                });
              default:
                throw StateError('Unexpected request: ${request.url.path}');
            }
          }),
        );
        addTearDown(() {
          ApiService.client.close();
          ApiService.client = previous;
        });

        // Use the real application router, including session restoration and the
        // unknown-route fallback that previously hid the wide-layout bug.
        await tester.pumpWidget(const AgriConnectApp());
        await tester.pumpAndSettle();
        expect(find.byType(FarmerDashboardScreen), findsOneWidget);
        final dashboardContext = tester.element(
          find.byType(FarmerDashboardScreen),
        );
        final crops = dashboardContext.read<CropProvider>();
        crops.weatherAlert = WeatherAlertModel(
          title: 'Test weather alert',
          description: 'Test only',
        );
        crops.notifyListeners();
        await tester.pumpAndSettle();
        final entries = <(Type, String)>[
          (WeatherToday, 'Weather Forecast'),
          (FarmerOverview, 'Weather'),
          (AttentionNeeded, 'Test weather alert'),
          (QuickActions, 'Weather'),
        ];
        for (var i = 0; i < entries.length; i++) {
          final (widgetType, label) = entries[i];
          final target = find.descendant(
            of: find.byType(widgetType),
            matching: find.text(label),
          );
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
          expect(find.byType(WeatherForecastScreen), findsOneWidget);
          expect(find.text('Test City, PK'), findsOneWidget);
          expect(find.byType(SplashScreen), findsNothing);
          expect(find.byType(LoginScreen), findsNothing);
          expect(weatherLoads, i + 1);
          expect(sessionLoads, 1);
          if (widgetType != QuickActions) {
            expect(
              ModalRoute.of(
                tester.element(find.byType(WeatherForecastScreen)),
              )!.settings.name,
              '/weather',
            );
          }
          if (i == 0) {
            await tester.tap(find.byIcon(Icons.arrow_back_rounded));
          } else {
            await tester.binding.handlePopRoute();
          }
          await tester.pumpAndSettle();
          expect(find.byType(FarmerDashboardScreen), findsOneWidget);
          expect(find.byType(WeatherForecastScreen), findsNothing);
        }
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
