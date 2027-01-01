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

    final retrySeconds = int.tryParse(response.headers['retry-after'] ?? '');
    final String message;
    if (response.statusCode == 429) {
      // Render can reject requests before Django and return plain text/HTML.
      // Never retry authentication automatically or invent a retry countdown.
      final reason = data is Map ? _errorMessage(data) : 'Too many requests.';
      message = retrySeconds != null && retrySeconds > 0
          ? '$reason Please try again in $retrySeconds seconds.'
          : '$reason Please wait a few minutes and try again.';
    } else {
      message = _errorMessage(data);
    }

    throw ApiException(
      response.statusCode,
      message,
      retryAfterSeconds: retrySeconds != null && retrySeconds > 0
          ? retrySeconds
          : null,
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

  static String _errorMessage(dynamic data) {
    if (data is Map) {
      for (final key in ['message', 'detail', 'error']) {
        final values = _validationMessages(data[key]);
        if (values.isNotEmpty) return values.join('\n');
      }
      final entries = data.entries.where(
        (entry) =>
            entry.value is String || entry.value is List || entry.value is Map,
      );
      final messages = <String>[];
      for (final entry in entries) {
        final values = _validationMessages(entry.value);
        // Keep existing single-field responses compatible. Label multiple
        // fields so identical errors such as "required" remain actionable.
        final label = entries.length > 1 && entry.key != 'non_field_errors'
            ? '${_fieldLabel(entry.key.toString())}: '
            : '';
        messages.addAll(values.map((value) => '$label$value'));
      }
      if (messages.isNotEmpty) return messages.join('\n');
    } else if (data is List) {
      final messages = _validationMessages(data);
      if (messages.isNotEmpty) return messages.join('\n');
    } else if (data is String &&
        data.trim().isNotEmpty &&
        !data.contains('<') &&
        data.length < 500) {
      return data;
    }
    return 'Unable to complete the request. Please try again later.';
  }

  static List<String> _validationMessages(dynamic value) {
    if (value is String) return [value];
    if (value is List) return value.expand(_validationMessages).toList();
    if (value is Map) {
      return value.entries
          .expand(
            (entry) => _validationMessages(entry.value).map(
              (message) => '${_fieldLabel(entry.key.toString())}: $message',
            ),
          )
          .toList();
    }
    return [];
  }

  static String _fieldLabel(String field) => switch (field) {
    'username' => 'Name',
    'password2' => 'Password confirmation',
    'non_field_errors' => 'Validation',
    _ =>
      field.isEmpty
          ? 'Field'
          : '${field[0].toUpperCase()}${field.substring(1).replaceAll('_', ' ')}',
  };
}

class ApiException implements Exception {
  const ApiException(
    this.statusCode,
    this.message, {
    this.adminAccessDenied = false,
    this.requiresEmailVerification = false,
    this.retryAfterSeconds,
  });

  final bool adminAccessDenied;
  final bool requiresEmailVerification;
  final int? retryAfterSeconds;
  final int statusCode;
  final String message;

  @override
  String toString() => 'Exception: $message';
}
