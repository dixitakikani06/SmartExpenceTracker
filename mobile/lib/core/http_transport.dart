import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import 'api_constants.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});
  final String message;

  /// Null when the server was never reached.
  final int? statusCode;

  /// The server says this session is over. Anything else may be a passing problem.
  bool get isSessionOver => statusCode == 401;

  @override
  String toString() => message;
}

/// One API call. Kept as data so it can be sent again after a token refresh.
class ApiRequest {
  const ApiRequest(this.method, this.path, {this.query, this.json, this.file});

  final String method;
  final String path;
  final Map<String, String>? query;
  final Object? json;

  /// Sent as multipart form field "file".
  final Uint8List? file;
}

/// Sends requests to the .NET API and turns every failure into an [ApiException].
/// Knows nothing about sessions; see AuthorizedClient for that.
class HttpTransport {
  HttpTransport([http.Client? client, String? baseUrl])
      : _http = client ?? http.Client(),
        _base = baseUrl ?? ApiConstants.baseUrl;

  final http.Client _http;
  final String _base;

  Future<http.Response> send(ApiRequest call, {String? accessToken}) async {
    final uri = Uri.parse('$_base${call.path}').replace(queryParameters: call.query);
    final request = _build(call, uri)..headers['Accept'] = 'application/json';
    if (accessToken != null) request.headers['Authorization'] = 'Bearer $accessToken';

    final http.Response response;
    try {
      response = await _exchange(request).timeout(ApiConstants.timeout);
    } on TimeoutException {
      throw ApiException('The server did not answer in time. Please try again.');
    } on SocketException {
      throw ApiException(_unreachable);
    } on HandshakeException {
      throw ApiException('Could not make a secure connection to the server.');
    } on http.ClientException {
      throw ApiException(_unreachable);
    }

    if (response.statusCode >= 400) {
      throw ApiException(_problemMessage(response), statusCode: response.statusCode);
    }
    return response;
  }

  String get _unreachable => ApiConstants.isDev
      ? 'Cannot reach the server at $_base. Is the API running, and is this phone on the same Wi-Fi?'
      : 'Cannot reach the server. Check your internet connection.';

  Future<http.Response> _exchange(http.BaseRequest request) async =>
      http.Response.fromStream(await _http.send(request));

  static http.BaseRequest _build(ApiRequest call, Uri uri) {
    if (call.file case final bytes?) {
      return http.MultipartRequest(call.method, uri)
        ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: 'photo'));
    }
    final request = http.Request(call.method, uri);
    if (call.json case final body?) {
      request
        ..headers['Content-Type'] = 'application/json'
        ..body = jsonEncode(body);
    }
    return request;
  }

  /// Reads an RFC 7807 problem response into one line.
  static String _problemMessage(http.Response r) {
    Map<String, dynamic> problem;
    try {
      problem = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {
      problem = const {};
    }

    final errors = problem['errors'];
    if (errors is Map<String, dynamic> && errors.isNotEmpty) {
      return errors.values.expand((v) => (v as List).cast<String>()).join(' ');
    }
    if (problem['detail'] case final String detail) return detail;
    return switch (r.statusCode) {
      401 => 'Your session has ended. Please sign in again.',
      413 => 'That file is too large.',
      429 => 'Too many requests. Wait a minute and try again.',
      >= 500 => 'The server had a problem. Please try again later.',
      _ => (problem['title'] ?? 'Request failed (${r.statusCode})').toString(),
    };
  }
}

extension JsonBody on http.Response {
  dynamic get json => body.isEmpty ? null : jsonDecode(utf8.decode(bodyBytes));
}
