class AuthTokens {
  const AuthTokens({required this.access, required this.refresh});
  final String access;
  final String refresh;

  factory AuthTokens.fromJson(Map<String, dynamic> j) =>
      AuthTokens(access: j['accessToken'] as String, refresh: j['refreshToken'] as String);
}

class UserProfile {
  const UserProfile({
    required this.id,
    required this.phoneNumber,
    required this.isBiometricEnabled,
    this.fullName,
    this.email,
    this.country,
    this.photoVersion,
  });

  final String id;
  final String phoneNumber;
  final String? fullName;
  final String? email;
  final String? country;

  /// Changes whenever the photo does; null when there is none.
  final String? photoVersion;
  final bool isBiometricEnabled;

  String get displayName => fullName ?? phoneNumber;

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        id: j['id'] as String,
        phoneNumber: j['phoneNumber'] as String,
        fullName: j['fullName'] as String?,
        email: j['email'] as String?,
        country: j['country'] as String?,
        photoVersion: j['photoVersion'] as String?,
        isBiometricEnabled: j['isBiometricEnabled'] as bool,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'phoneNumber': phoneNumber,
        'fullName': fullName,
        'email': email,
        'country': country,
        'photoVersion': photoVersion,
        'isBiometricEnabled': isBiometricEnabled,
      };
}
