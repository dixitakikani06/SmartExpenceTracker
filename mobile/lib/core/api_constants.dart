enum Environment { dev, prod }

/// Server addresses and API paths, all in one place.
///
/// To switch servers, change [current] and rebuild the app:
///   - dev:  your PC on the same Wi-Fi. Start the API with `dotnet run --launch-profile lan`.
///   - prod: the live server (HTTPS).
class ApiConstants {
  ApiConstants._();

  static const Environment current = Environment.dev;

  // Base URLs per environment (no trailing slash).
  // dev: this PC's IP on the local network. Check it with `ipconfig` if it changes.
  //   Test in the phone's browser: http://192.168.1.88:5092/health
  //   On the PC itself:            http://localhost:5092/health
  // Use another address without editing this file:
  //   Emulator:   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5092
  //   USB cable:  adb reverse tcp:5092 tcp:5092
  //               flutter run --dart-define=API_BASE_URL=http://localhost:5092
  static const String devBaseUrl = String.fromEnvironment('API_BASE_URL', defaultValue: 'http://192.168.1.88:5092');
  static const String prodBaseUrl = 'https://api.yourdomain.com';

  static String get baseUrl => switch (current) {
        Environment.dev => devBaseUrl,
        Environment.prod => prodBaseUrl,
      };

  static bool get isDev => current == Environment.dev;

  // Timeouts
  static const Duration timeout = Duration(seconds: 30);

  // Health
  static const String health = '/health';

  // Auth (no session needed)
  static const String sendOtp = '/api/v1/auth/send-otp';
  static const String verifyOtp = '/api/v1/auth/verify-otp';
  static const String refreshToken = '/api/v1/auth/refresh-token';
  static const String logout = '/api/v1/auth/logout';

  // Profile
  static const String profile = '/api/v1/users/profile';
  static const String profileBiometric = '/api/v1/users/profile/biometric';
  static const String profilePhoto = '/api/v1/users/profile/photo';

  // Expenses
  static const String smsBatch = '/api/v1/sms/batch';
  static const String dashboardMonthly = '/api/v1/dashboard/monthly';
  static const String dashboardTrend = '/api/v1/dashboard/trend';
  static const String transactions = '/api/v1/transactions';
  static String transaction(String id) => '/api/v1/transactions/$id';
  static const String categories = '/api/v1/categories';
}
