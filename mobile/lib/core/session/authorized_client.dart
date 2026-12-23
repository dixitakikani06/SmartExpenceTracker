import 'package:http/http.dart' as http;

import '../http_transport.dart';
import 'session_manager.dart';

/// Sends requests as the signed-in user, refreshing an expired access token once.
class AuthorizedClient {
  AuthorizedClient(this._transport, this._session);

  final HttpTransport _transport;
  final SessionManager _session;

  Future<http.Response> send(ApiRequest request) async {
    final tokens = _session.tokens;
    if (tokens == null) throw ApiException('Please sign in again.', statusCode: 401);
    try {
      return await _transport.send(request, accessToken: tokens.access);
    } on ApiException catch (e) {
      if (!e.isSessionOver) rethrow;
    }
    final fresh = await _session.refresh(tokens);
    return _transport.send(request, accessToken: fresh.access);
  }
}
