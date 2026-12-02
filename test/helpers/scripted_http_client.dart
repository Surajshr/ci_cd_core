import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

typedef ScriptedHttpHandler = FutureOr<http.Response> Function(
  http.BaseRequest request,
);

/// Deterministic HTTP client for GitLab API unit tests.
class ScriptedHttpClient extends http.BaseClient {
  ScriptedHttpClient(this._handler);

  final ScriptedHttpHandler _handler;
  final List<http.BaseRequest> requests = [];

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    requests.add(request);
    final response = await _handler(request);
    return http.StreamedResponse(
      Stream<List<int>>.fromIterable([response.bodyBytes]),
      response.statusCode,
      headers: response.headers,
      reasonPhrase: response.reasonPhrase,
      request: request,
    );
  }
}

http.Response jsonResponse(
  Object? body, {
  int statusCode = 200,
  Map<String, String>? headers,
}) {
  return http.Response(
    body == null ? '' : jsonEncode(body),
    statusCode,
    headers: {
      'content-type': 'application/json',
      ...?headers,
    },
  );
}
