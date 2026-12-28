import '../models/weather_model.dart';
import 'api_service.dart';

class WeatherException implements Exception {
  const WeatherException._(this.message);

  final String message;

  @override
  String toString() => message;
}

class WeatherService {
  static const failureMessage = 'Unable to load weather. Please try again.';

  static Future<WeatherModel> getWeather({
    double? latitude,
    double? longitude,
    String? city,
  }) async {
    String endpoint;

    if (city != null && city.trim().isNotEmpty) {
      endpoint = "/weather/?city=${Uri.encodeComponent(city.trim())}";
    } else {
      endpoint = "/weather/?latitude=$latitude&longitude=$longitude";
    }

    try {
      final response = await ApiService.get(endpoint, auth: false);
      if (response is Map<String, dynamic> && response['success'] == true) {
        return WeatherModel.fromJson(response);
      }
      throw const WeatherException._(failureMessage);
    } on WeatherException {
      rethrow;
    } on ApiException catch (error) {
      // Only fixed messages leave this boundary. Response bodies and transport
      // exceptions may contain upstream URLs or credentials.
      throw WeatherException._(switch (error.statusCode) {
        400 => 'Please enter a city or valid location.',
        404 => 'City not found',
        429 => 'Too many weather requests. Please try again later.',
        _ => failureMessage,
      });
    } catch (_) {
      throw const WeatherException._(failureMessage);
    }
  }
}
