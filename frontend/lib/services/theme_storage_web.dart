import 'dart:js_interop';

import 'package:flutter/material.dart';

import '../core/config/app_config.dart';
import 'theme_storage.dart';

@JS('localStorage')
external _BrowserStorage? get _browserLocalStorage;

extension type _BrowserStorage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
}

/// Browser `localStorage`-backed [ThemeStorage] for Flutter Web.
class WebLocalThemeStorage implements ThemeStorage {
  const WebLocalThemeStorage({this.storageKey = AppConfig.themeStorageKey});

  final String storageKey;

  @override
  ThemeMode? readThemeMode() {
    try {
      final raw = _browserLocalStorage?.getItem(storageKey.toJS)?.toDart;
      return decodeThemeMode(raw);
    } catch (_) {
      return null;
    }
  }

  @override
  void writeThemeMode(ThemeMode mode) {
    try {
      _browserLocalStorage?.setItem(
        storageKey.toJS,
        encodeThemeMode(mode).toJS,
      );
    } catch (_) {
      // Ignore storage errors (e.g. private browsing or quota restrictions).
    }
  }
}

/// Creates the web [ThemeStorage] backed by browser `localStorage`.
ThemeStorage createPlatformThemeStorage() => const WebLocalThemeStorage();
