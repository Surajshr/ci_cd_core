import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:logging/logging.dart';

import 'gitlab_exceptions.dart';

/// Low-level GitLab REST API client.
///
/// Commands must not use this directly; prefer dedicated GitLab services.
class GitlabClient {
  GitlabClient({
    required String baseUrl,
    required this._token,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 30),
    Logger? logger,
  })  : baseUrl = normalizeBaseUrl(baseUrl),
        _http = httpClient ?? http.Client(),
        _ownsClient = httpClient == null,
        _log = logger ?? Logger('mobile_deploy.gitlab.client');

  final String baseUrl;
  final String _token;
  final http.Client _http;
  final bool _ownsClient;
  final Duration timeout;
  final Logger _log;

  static String normalizeBaseUrl(String raw) {
    var value = raw.trim();
    if (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      value = 'https://$value';
    }
    return value;
  }

  Uri apiUri(String path, [Map<String, String>? query]) {
    final normalized = path.startsWith('/') ? path : '/$path';
    return Uri.parse(
      '$baseUrl/api/v4$normalized',
    ).replace(queryParameters: query);
  }

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, String>? query,
  }) async {
    final response = await send('GET', path, query: query);
    return _decodeObject(response);
  }

  Future<List<dynamic>> getJsonList(
    String path, {
    Map<String, String>? query,
  }) async {
    final response = await send('GET', path, query: query);
    return _decodeList(response);
  }

  /// Fetches all pages using GitLab `X-Next-Page` pagination.
  Future<List<Map<String, dynamic>>> getPaginated(
    String path, {
    Map<String, String>? query,
    int perPage = 100,
  }) async {
    final results = <Map<String, dynamic>>[];
    var page = 1;

    while (true) {
      final pageQuery = <String, String>{
        ...?query,
        'page': '$page',
        'per_page': '$perPage',
      };
      final response = await send('GET', path, query: pageQuery);
      final chunk = _decodeList(response);
      for (final item in chunk) {
        if (item is Map<String, dynamic>) {
          results.add(item);
        } else if (item is Map) {
          results.add(item.map((k, v) => MapEntry(k.toString(), v)));
        }
      }

      final next = response.headers['x-next-page'];
      if (next == null || next.isEmpty) {
        break;
      }
      page = int.tryParse(next) ?? (page + 1);
    }

    return results;
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final response = await send('POST', path, query: query, body: body);
    return _decodeObject(response);
  }

  Future<Map<String, dynamic>> putJson(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? query,
  }) async {
    final response = await send('PUT', path, query: query, body: body);
    return _decodeObject(response);
  }

  Future<void> delete(
    String path, {
    Map<String, String>? query,
  }) async {
    await send('DELETE', path, query: query);
  }

  Future<http.Response> send(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final uri = apiUri(path, query);
    final headers = <String, String>{
      'PRIVATE-TOKEN': _token,
      'Accept': 'application/json',
      if (body != null) 'Content-Type': 'application/json',
    };

    _log.fine('$method ${uri.replace(queryParameters: {})}');

    try {
      final request = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) {
        request.body = jsonEncode(body);
      }

      final streamed = await _http.send(request).timeout(timeout);
      final response = await http.Response.fromStream(streamed).timeout(timeout);
      return _handleResponse(response);
    } on TimeoutException {
      throw const GitlabTimeoutException();
    } on http.ClientException catch (error) {
      throw GitlabException(
        'GitLab network request failed.',
        details: error.message,
        cause: error,
      );
    }
  }

  http.Response _handleResponse(http.Response response) {
    final code = response.statusCode;
    if (code >= 200 && code < 300) {
      return response;
    }

    switch (code) {
      case 401:
        throw const GitlabUnauthorizedException();
      case 403:
        throw const GitlabForbiddenException();
      case 404:
        throw const GitlabNotFoundException();
      case 429:
        final retryAfterHeader = response.headers['retry-after'];
        final seconds = int.tryParse(retryAfterHeader ?? '');
        throw GitlabRateLimitException(
          retryAfter: seconds == null ? null : Duration(seconds: seconds),
        );
      default:
        throw GitlabException(
          'GitLab API request failed with status $code.',
          statusCode: code,
          details: _safeErrorBody(response.body),
        );
    }
  }

  String _safeErrorBody(String body) {
    // Avoid echoing large bodies or accidental tokens.
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      return 'No error body.';
    }
    if (trimmed.length <= 300) {
      return trimmed;
    }
    return '${trimmed.substring(0, 300)}…';
  }

  Map<String, dynamic> _decodeObject(http.Response response) {
    if (response.body.isEmpty) {
      return <String, dynamic>{};
    }
    final decoded = jsonDecode(response.body);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }
    if (decoded is Map) {
      return decoded.map((k, v) => MapEntry(k.toString(), v));
    }
    throw const GitlabException('Expected a JSON object from GitLab.');
  }

  List<dynamic> _decodeList(http.Response response) {
    if (response.body.isEmpty) {
      return const [];
    }
    final decoded = jsonDecode(response.body);
    if (decoded is List) {
      return decoded;
    }
    throw const GitlabException('Expected a JSON array from GitLab.');
  }

  void close() {
    if (_ownsClient) {
      _http.close();
    }
  }
}
