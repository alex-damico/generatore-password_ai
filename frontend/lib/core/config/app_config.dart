/// Application-wide configuration and defaults.
abstract final class AppConfig {
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:5000',
  );

  static const String generatePasswordPath = '/genera-password';
  static const String savedPasswordsPath = '/saved-passwords';
  static const String themeStorageKey = 'app_theme_mode';
  static const Duration requestTimeout = Duration(seconds: 10);

  static const int defaultPasswordLength = 16;
  static const int defaultWordCount = 4;
  static const String defaultSeparator = '-';

  static const int maxServiceNameLength = 100;
  static const int maxUsernameLength = 150;
  static const int maxPasswordLength = 256;

  static Uri get generatePasswordUri =>
      Uri.parse('$apiBaseUrl$generatePasswordPath');

  static Uri get savedPasswordsUri =>
      Uri.parse('$apiBaseUrl$savedPasswordsPath');

  static Uri savedPasswordByIdUri(int id) =>
      Uri.parse('$apiBaseUrl$savedPasswordsPath/$id');
}
