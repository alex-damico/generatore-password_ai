/// Application-wide configuration and defaults.
abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:5000',
  );

  static const String generatePasswordPath = '/genera-password';
  static const Duration requestTimeout = Duration(seconds: 10);

  static const int defaultPasswordLength = 16;
  static const int defaultWordCount = 4;
  static const String defaultSeparator = '-';

  static Uri get generatePasswordUri =>
      Uri.parse('$apiBaseUrl$generatePasswordPath');
}
