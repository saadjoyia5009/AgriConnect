import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../utils/token_storage.dart';

/// Adds credentials to application API requests and retries a rejected
/// request once. Login, refresh and revocation use the raw client.
class SessionClient extends http.BaseClient {
  SessionClient(this.publicClient);

  final http.Client publicClient;
  static const _timeout = Duration(seconds: 15);
  final _expired = StreamController<void>.broadcast(sync: true);
  Stream<void> get expired => _expired.stream;
  final _adminDenied = StreamController<void>.broadcast(sync: true);
  Stream<void> get adminDenied => _adminDenied.stream;

  Future<void> _storageQueue = Future.value();
  Future<String?>? _refreshing;
  int _generation = 0;

  Future<T> _withStorage<T>(Future<T> Function() operation) {
    final result = _storageQueue.then((_) => operation());
    _storageQueue = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<void> saveSession(String access, String refresh) =>
      _withStorage(() async {
        _generation++;
        _refreshing = null;
        await TokenStorage.saveTokens(access, refresh);
      });

  Future<bool> hasSession() => _withStorage(() async {
    return await TokenStorage.getAccessToken() != null ||
        await TokenStorage.getRefreshToken() != null;
  });

  Future<void> clearSession() => _withStorage(_clear);

  Future<void> _clear() async {
    _generation++;
    _refreshing = null;
    await TokenStorage.clearTokens();
  }

  /// Clears local credentials even when the server cannot be reached.
  Future<bool> logout() async {
    final refresh = await _withStorage(() async {
      final token = await TokenStorage.getRefreshToken();
      await _clear();
      return token;
    });
    if (refresh == null) return true;
    try {
      final response = await _postToken('/logout/', refresh);
      return response.statusCode == 200 || response.statusCode == 401;
    } on Exception {
      return false;
    }
  }

  Future<void> expireSession() => _withStorage(_expire);

  Future<void> _expire() async {
    try {
      await _clear();
    } finally {
      _expired.add(null);
    }
  }

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final (generation, access) = await _withStorage(() async {
      return (_generation, await TokenStorage.getAccessToken());
    });
    final url = Uri.parse(ApiConfig.baseUrl);
    if (request.url.origin != url.origin ||
        !request.url.path.startsWith('${url.path}/')) {
      throw ArgumentError(
        'Authenticated request is outside the application API.',
      );
    }

    // All current uploads are already loaded in memory. Finalize once so the
    // exact same multipart fields, boundary and image bytes can be replayed.
    final bytes = await request.finalize().toBytes();
    Future<http.StreamedResponse> sendWith(String? token) async {
      if (generation != _generation) {
        throw http.ClientException('The session changed.', request.url);
      }
      final copy = http.Request(request.method, request.url)
        ..bodyBytes = bytes
        ..followRedirects = false
        ..persistentConnection = request.persistentConnection
        ..headers.addAll(request.headers);
      copy.headers.remove('Authorization');
      if (token != null) copy.headers['Authorization'] = 'Bearer $token';
      final response = await publicClient.send(copy);
      if (generation != _generation) {
        await response.stream.drain<void>();
        throw http.ClientException('The session changed.', request.url);
      }
      if (response.statusCode == 403 &&
          request.url.path.startsWith('${url.path}/admin/')) {
        _adminDenied.add(null);
      }
      return response;
    }

    var response = await sendWith(access);
    if (response.statusCode != 401) return response;
    final rejected = await http.Response.fromStream(response);
    // Look up the replacement under the same lock as session writes. Do not
    // hold that lock while waiting for the network or other refresh callers.
    final (current, refreshing) = await _withStorage(() async {
      if (generation != _generation) return (null, null);
      final latest = await TokenStorage.getAccessToken();
      if (latest != null && latest != access) return (latest, null);
      final refresh = await TokenStorage.getRefreshToken();
      if (refresh == null) {
        if (access != null) await _expire();
        return (null, null);
      }
      return (null, _refreshing ??= _startRefresh(generation, refresh));
    });

    final replacement = current ?? await refreshing;
    if (replacement == null || generation != _generation) {
      return http.StreamedResponse(
        Stream.value(rejected.bodyBytes),
        401,
        headers: rejected.headers,
        request: request,
      );
    }

    response = await sendWith(replacement);
    if (response.statusCode == 401) {
      await _withStorage(() async {
        if (generation == _generation &&
            await TokenStorage.getAccessToken() == replacement) {
          await _expire();
        }
      });
    }
    return response;
  }

  Future<String?> _startRefresh(int generation, String refresh) {
    final operation = _refresh(generation, refresh);
    return operation.whenComplete(() {
      if (generation == _generation) _refreshing = null;
    });
  }

  Future<String?> _refresh(int generation, String refresh) async {
    final response = await _postToken('/token/refresh/', refresh);
    if (response.statusCode == 400 ||
        response.statusCode == 401 ||
        response.statusCode == 403) {
      await _withStorage(() async {
        if (generation == _generation) await _expire();
      });
      return null;
    }
    if (response.statusCode != 200) {
      throw http.ClientException('Could not refresh your session. Try again.');
    }
    final data = jsonDecode(response.body);
    final access = data is Map ? data['access'] : null;
    if (access is! String || access.isEmpty) {
      throw const FormatException('Invalid token refresh response.');
    }
    return _withStorage(() async {
      if (generation != _generation) return null;
      await TokenStorage.saveTokens(access, refresh);
      return access;
    });
  }

  Future<http.Response> _postToken(String endpoint, String refresh) {
    return publicClient
        .post(
          Uri.parse('${ApiConfig.baseUrl}$endpoint'),
          headers: {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({'refresh': refresh}),
        )
        .timeout(_timeout);
  }

  @override
  void close() {
    _adminDenied.close();
    _expired.close();
    publicClient.close();
  }
}
