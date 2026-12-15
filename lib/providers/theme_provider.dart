import 'package:flutter/material.dart';
import '../services/cache_service.dart';
import '../theme/app_theme.dart';

class ThemeProvider extends ChangeNotifier {
  ThemeMode _themeMode = _parseMode(CacheService.getSavedThemeMode());
  bool _isBlackMode = CacheService.getIsBlackMode();

  ThemeMode get themeMode => _themeMode;
  bool get isBlackMode => _isBlackMode;

  ThemeData get resolvedDarkTheme =>
      _isBlackMode ? AppTheme.blackTheme : AppTheme.darkTheme;

  bool isEffectivelyDark(BuildContext context) {
    if (_themeMode == ThemeMode.dark) return true;
    if (_themeMode == ThemeMode.light) return false;
    return MediaQuery.platformBrightnessOf(context) == Brightness.dark;
  }

  String get modeKey {
    switch (_themeMode) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.dark:
        return 'dark';
      case ThemeMode.system:
        return 'system';
    }
  }

  String get modeLabel {
    switch (_themeMode) {
      case ThemeMode.light:
        return 'Light';
      case ThemeMode.dark:
        return 'Dark';
      case ThemeMode.system:
        return 'System Default';
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await CacheService.saveThemeMode(modeKey);
  }

  Future<void> setBlackMode(bool enabled) async {
    if (_isBlackMode == enabled) return;
    _isBlackMode = enabled;
    notifyListeners();
    await CacheService.saveIsBlackMode(enabled);
  }

  static ThemeMode _parseMode(String raw) {
    switch (raw.toLowerCase().trim()) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }
}
