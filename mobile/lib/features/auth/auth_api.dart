import '../../core/api_constants.dart';
import '../../core/http_transport.dart';
import '../../core/session/session_models.dart';

class SentOtp {
  const SentOtp({required this.resendAfter, this.developmentCode});
  final Duration resendAfter;

  /// Filled in by a development server only.
  final String? developmentCode;
}

/// Sign-in calls, which need no session.
class AuthApi {
  AuthApi(this._transport);
  final HttpTransport _transport;

  Future<SentOtp> sendOtp(String phone) async {
    final j = await _post(ApiConstants.sendOtp, {'phoneNumber': phone}) as Map<String, dynamic>;
    return SentOtp(
      resendAfter: Duration(seconds: j['resendAfterSeconds'] as int),
      developmentCode: j['developmentCode'] as String?,
    );
  }

  Future<(AuthTokens, UserProfile)> verifyOtp(String phone, String code) async {
    final j = await _post(ApiConstants.verifyOtp, {'phoneNumber': phone, 'code': code}) as Map<String, dynamic>;
    return (
      AuthTokens.fromJson(j['tokens'] as Map<String, dynamic>),
      UserProfile.fromJson(j['user'] as Map<String, dynamic>),
    );
  }

  Future<void> logout(String refreshToken) => _post(ApiConstants.logout, {'refreshToken': refreshToken});

  Future<dynamic> _post(String path, Object body) async =>
      (await _transport.send(ApiRequest('POST', path, json: body))).json;
}
