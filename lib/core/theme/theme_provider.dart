import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:quickstock/core/auth/data/role_storage.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const String _prefKey = 'themeMode';
  bool _hasUserOverridden = false;

  @override
  ThemeMode build() {
    final isTestBinding = WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding');
    if (!isTestBinding) {
      _hydrateSavedThemeMode();
    }
    return ThemeMode.system;
  }

  Future<void> _hydrateSavedThemeMode() async {
    final saved = await readUserPref(_prefKey);
    if (_hasUserOverridden || saved == null) return;
    final match = ThemeMode.values.where((m) => m.name == saved);
    if (match.isNotEmpty) {
      state = match.first;
    }
  }

  void setThemeMode(ThemeMode mode) {
    _hasUserOverridden = true;
    state = mode;
    writeUserPref(_prefKey, mode.name);
  }

  void toggleDark(bool isDark) {
    setThemeMode(isDark ? ThemeMode.dark : ThemeMode.light);
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
