import 'dart:async';
import 'dart:convert';

import 'package:agriconnect/config/api_config.dart';
import 'package:agriconnect/providers/language_provider.dart';
import 'package:agriconnect/providers/weather_provider.dart';
import 'package:agriconnect/screens/farmer/weather_forecast_screen.dart';
import 'package:agriconnect/services/api_service.dart';
import 'package:agriconnect/services/session_client.dart';
import 'package:agriconnect/services/weather_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const failureMessage = 'Unable to load weather. Please try again.';
// Synthetic credentials only. No real provider is contacted.
const upstreamUrl =
    'https://api.openweathermap.org/data/2.5/weather?appid=FAKE-WEATHER-KEY';
const sensitiveError = '$upstreamUrl Authorization: Bearer FAKE-TOKEN';

Map<String, dynamic> weatherResponse() => {
  'success': true,
  'location': 'Lahore, PK',
  'current': {
    'temperature': 25.5,
    'feels_like': 26,
    'humidity': 60,
    'wind_speed': 3,
    'description': 'clear sky',
    'weather_main': 'Clear',
    'clouds': 10,
  },
  'forecast': [
    {
      'time': '2030-01-01 12:00:00',
      'temperature': 24,
      'rain_chance': 10,
      'description': 'clear sky',
      'weather_main': 'Clear',
    },
  ],
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late SessionClient originalClient;
  late DebugPrintCallback originalDebugPrint;
  late List<String> logs;
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request) respond;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    originalClient = ApiService.client;
    originalDebugPrint = debugPrint;
    logs = [];
    requests = [];
    debugPrint = (String? message, {int? wrapWidth}) {
      logs.add(message ?? '');
    };
    respond = (_) async => http.Response(jsonEncode(weatherResponse()), 200);
    ApiService.client = SessionClient(
      MockClient((request) async {
        requests.add(request);
        return respond(request);
      }),
    );
  });

  tearDown(() {
    ApiService.client.close();
    ApiService.client = originalClient;
    debugPrint = originalDebugPrint;
  });

  Future<void> captureLogs(Future<void> Function() body) => runZoned(
    body,
    zoneSpecification: ZoneSpecification(
      print: (self, parent, zone, line) => logs.add(line),
    ),
  );

  test(
    'city search, coordinates and refresh keep the public API contract',
    () async {
      await captureLogs(() async {
        final provider = WeatherProvider();
        addTearDown(provider.dispose);
        await provider.fetchWeatherByCity('  Lahore & nearby  ');
        expect(provider.weather!.location, 'Lahore, PK');
        expect(provider.weather!.temperature, '25.5°C');
        expect(provider.weather!.forecast.single.rainChance, '10%');
        expect(provider.errorMessage, isNull);
        await provider.refreshWeather();
        expect(requests[0].url.queryParameters, {'city': 'Lahore & nearby'});
        expect(requests[1].url, requests[0].url);
        await provider.fetchWeatherForecast(latitude: 30.67, longitude: 73.10);
        await provider.refreshWeather();
        expect(requests[2].url.queryParameters, {
          'latitude': '30.67',
          'longitude': '73.1',
        });
        expect(requests[3].url, requests[2].url);
        for (final request in requests) {
          expect(request.method, 'GET');
          expect(request.url.origin, Uri.parse(ApiConfig.baseUrl).origin);
          expect(request.url.path, '/api/weather/');
          expect(request.headers.containsKey('authorization'), isFalse);
          expect(request.url.queryParameters.containsKey('appid'), isFalse);
        }
        expect(provider.isLoading, isFalse);
        expect(logs, isEmpty);
      });
    },
  );

  for (final status in [400, 401, 403, 404, 429, 500, 503]) {
    test(
      'HTTP $status hides response credentials in exceptions, UI state and logs',
      () async {
        respond = (_) async => http.Response(
          jsonEncode({'success': false, 'error': sensitiveError}),
          status,
        );
        await captureLogs(() async {
          final message = switch (status) {
            400 => 'Please enter a city or valid location.',
            404 => 'City not found',
            429 => 'Too many weather requests. Please try again later.',
            _ => failureMessage,
          };
          await expectLater(
            WeatherService.getWeather(city: 'Lahore'),
            throwsA(predicate<Object>((error) => error.toString() == message)),
          );
          final provider = WeatherProvider();
          addTearDown(provider.dispose);
          await provider.fetchWeatherByCity('Lahore');
          expect(provider.errorMessage, message);
          expect(provider.isLoading, isFalse);
          expect(provider.weather, isNull);
          expect(logs, isEmpty);
        });
      },
    );
  }

  test(
    'untrusted response bodies and transport errors never escape weather boundary',
    () async {
      final failures = <Future<http.Response> Function(http.Request)>[
        (_) async => http.Response(
          jsonEncode({'success': false, 'error': sensitiveError}),
          200,
        ),
        (_) async => http.Response('<html>$sensitiveError</html>', 502),
        (_) async => http.Response(sensitiveError, 200),
        (_) async => http.Response(
          jsonEncode({'success': true, 'current': sensitiveError}),
          200,
        ),
        (_) async =>
            throw http.ClientException(sensitiveError, Uri.parse(upstreamUrl)),
        (_) async => throw TimeoutException(sensitiveError),
        (_) async => throw FormatException(sensitiveError, sensitiveError),
      ];
      await captureLogs(() async {
        final provider = WeatherProvider();
        addTearDown(provider.dispose);
        for (final failure in failures) {
          respond = failure;
          await expectLater(
            WeatherService.getWeather(latitude: 30.67, longitude: 73.1),
            throwsA(
              predicate<Object>((error) => error.toString() == failureMessage),
            ),
          );
          await provider.fetchWeatherForecast(latitude: 30.67, longitude: 73.1);
          expect(provider.errorMessage, failureMessage);
          expect(provider.isLoading, isFalse);
          expect(logs, isEmpty);
        }
      });
    },
  );

  testWidgets('forecast screen shows safe failure and retry recovers', (
    tester,
  ) async {
    respond = (_) async =>
        http.Response(jsonEncode({'error': sensitiveError}), 503);
    final provider = WeatherProvider();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: provider),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ],
        child: const MaterialApp(home: WeatherForecastScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(failureMessage), findsOneWidget);
    expect(find.textContaining('FAKE-WEATHER-KEY'), findsNothing);
    expect(find.textContaining('FAKE-TOKEN'), findsNothing);
    expect(find.textContaining('openweathermap.org'), findsNothing);
    expect(logs, isEmpty);
    respond = (_) async => http.Response(jsonEncode(weatherResponse()), 200);
    await tester.tap(find.byWidgetPredicate((widget) => widget is ElevatedButton));
    await tester.pumpAndSettle();
    expect(provider.errorMessage, isNull);
    expect(provider.weather!.location, 'Lahore, PK');
    expect(find.text(failureMessage), findsNothing);
    expect(logs, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    provider.dispose();
    // Widget-test invariants run before the outer tearDown callback.
    debugPrint = tester.binding.debugPrintOverride;
  });
}
