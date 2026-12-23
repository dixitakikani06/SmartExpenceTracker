import 'dart:typed_data';

import '../../core/api_constants.dart';
import '../../core/http_transport.dart';
import '../../core/session/authorized_client.dart';
import '../../core/session/session_models.dart';

/// The signed-in user's own profile.
class ProfileApi {
  ProfileApi(this._client);
  final AuthorizedClient _client;

  Future<UserProfile> get() => _profile(const ApiRequest('GET', ApiConstants.profile));

  Future<UserProfile> update({required String fullName, String? email, String? country}) =>
      _profile(ApiRequest('PUT', ApiConstants.profile, json: {'fullName': fullName, 'email': email, 'country': country}));

  Future<UserProfile> setBiometric(bool enabled) =>
      _profile(ApiRequest('PUT', ApiConstants.profileBiometric, json: {'isEnabled': enabled}));

  Future<UserProfile> uploadPhoto(Uint8List bytes) => _profile(ApiRequest('POST', ApiConstants.profilePhoto, file: bytes));

  Future<Uint8List> photo() async => (await _client.send(const ApiRequest('GET', ApiConstants.profilePhoto))).bodyBytes;

  Future<UserProfile> _profile(ApiRequest request) async =>
      UserProfile.fromJson((await _client.send(request)).json as Map<String, dynamic>);
}
