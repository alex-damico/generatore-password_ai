import 'theme_storage.dart';

/// Fallback factory for non-web environments (e.g. Flutter VM widget tests).
ThemeStorage createPlatformThemeStorage() => InMemoryThemeStorage();
