import 'dart:async';

import '../api_constants.dart';
import '../http_transport.dart';
import 'session_models.dart';
import 'session_store.dart';

/// Holds the current tokens and replaces them when they expire.
class SessionManager {
  SessionManager(this._transport, this._store);

  final HttpTransport _transport;
  final SessionStore _store;
  final _expired = StreamController<void>.broadcast();

  AuthTokens? _tokens;
  Future<AuthTokens>? _refreshing;

  /// Fires when the server ends the session. Network trouble never triggers it.
  Stream<void> get expired => _expired.stream;

  AuthTokens? get tokens => _tokens;

  /// Reads the saved session. Returns false when there is none.
  Future<bool> restore() async => (_tokens = await _store.readTokens()) != null;

  Future<void> start(AuthTokens tokens) async {
    _tokens = tokens;
    await _store.saveTokens(tokens);
  }

  Future<void> end() async {
    _tokens = null;
    await _store.clearTokens();
  }

  /// New tokens to use in place of [rejected].
  ///
  /// The server accepts each refresh token once, so calls that fail together must
  /// share one refresh; a second one would look like a stolen token and end the session.
  Future<AuthTokens> refresh(AuthTokens rejected) async {
    final current = _tokens;
    if (current == null) throw ApiException('Please sign in again.', statusCode: 401);
    if (current.access != rejected.access) return current; // another call already refreshed
    return _refreshing ??= _refresh(current).whenComplete(() => _refreshing = null);
  }

  /// Tokens saved by someone else since [old] was read, adopted as the current ones.
  Future<AuthTokens?> _newerSaved(AuthTokens old) async {
    final saved = await _store.readTokens();
    if (saved == null || saved.refresh == old.refresh || !identical(_tokens, old)) return null;
    _tokens = saved;
    return saved;
  }

  Future<AuthTokens> _refresh(AuthTokens old) async {
    // The background SMS upload (background_main.dart) shares the saved session and may
    // have refreshed it already; the old refresh token would then be refused.
    if (await _newerSaved(old) case final saved?) return saved;
    try {
      final response = await _transport.send(
        ApiRequest('POST', ApiConstants.refreshToken, json: {'refreshToken': old.refresh}),
      );
      final fresh = AuthTokens.fromJson(response.json as Map<String, dynamic>);
      // Signed out while waiting: do not bring the session back.
      if (!identical(_tokens, old)) throw ApiException('Please sign in again.', statusCode: 401);
      await start(fresh);
      return fresh;
    } on ApiException catch (e) {
      if (e.isSessionOver && identical(_tokens, old)) {
        // Refreshed elsewhere while this request was on its way.
        if (await _newerSaved(old) case final saved?) return saved;
        await end();
        _expired.add(null);
      }
      rethrow;
    }
  }
}
