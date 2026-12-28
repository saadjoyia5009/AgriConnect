import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'session_client.dart';

class ApiService {
  static SessionClient client = SessionClient(http.Client());

  static http.Client _client(bool auth) => auth ? client : client.publicClient;

  static Uri _url(String endpoint) {
    return Uri.parse("${ApiConfig.baseUrl}$endpoint");
  }

  static const _headers = <String, String>{
    "Content-Type": "application/json",
    "Accept": "application/json",
  };

  static Future<dynamic> get(String endpoint, {bool auth = false}) async {
    final response = await _client(auth).get(_url(endpoint), headers: _headers);

    return handleResponse(response);
  }

  static Future<dynamic> post(
    String endpoint,
    Map<String, dynamic> body, {
    bool auth = false,
  }) async {
    final response = await _client(
      auth,
    ).post(_url(endpoint), headers: _headers, body: jsonEncode(body));

    return handleResponse(response);
  }

  static Future<dynamic> patch(
    String endpoint,
    Map<String, dynamic> body, {
    bool auth = false,
  }) async {
    final response = await _client(
      auth,
    ).patch(_url(endpoint), headers: _headers, body: jsonEncode(body));

    return handleResponse(response);
  }

  static Future<dynamic> delete(String endpoint, {bool auth = false}) async {
    final response = await _client(
      auth,
    ).delete(_url(endpoint), headers: _headers);

    return handleResponse(response);
  }

  static dynamic handleResponse(http.Response response) {
    dynamic data;

    try {
      data = response.body.isNotEmpty ? jsonDecode(response.body) : null;
    } catch (_) {
      data = response.body;
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return data;
    }

    String message = "Something went wrong";

    if (data is Map) {
      if (data["message"] != null) {
        message = data["message"].toString();
      } else if (data["detail"] != null) {
        message = data["detail"].toString();
      } else if (data["error"] != null) {
        message = data["error"].toString();
      } else if (data.isNotEmpty) {
        final firstValue = data.values.first;

        if (firstValue is List && firstValue.isNotEmpty) {
          message = firstValue.first.toString();
        } else {
          message = firstValue.toString();
        }
      }
    } else if (data != null) {
      message = data.toString();
    }

    throw ApiException(
      response.statusCode,
      message,
      adminAccessDenied:
          response.statusCode == 403 &&
          data is Map &&
          (data['admin_access_denied'] == true ||
              data['admin_configuration_error'] == true),
      requiresEmailVerification:
          response.statusCode == 403 &&
          data is Map &&
          data['requires_email_verification'] == true,
    );
  }
}

class ApiException implements Exception {
  const ApiException(
    this.statusCode,
    this.message, {
    this.adminAccessDenied = false,
    this.requiresEmailVerification = false,
  });

  final bool adminAccessDenied;
  final bool requiresEmailVerification;
  final int statusCode;
  final String message;

  @override
  String toString() => 'Exception: $message';
}
