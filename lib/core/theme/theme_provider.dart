import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/daos/settings_dao.dart';
import '../database/database_provider.dart';

class ThemeModeNotifier extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async {
    final settingsDao = ref.watch(settingsDaoProvider);
    final savedValue = await settingsDao.getValue(SettingKeys.themeMode);
    return _fromStorageValue(savedValue);
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = AsyncData(mode);

    final settingsDao = ref.read(settingsDaoProvider);
    await settingsDao.setValue(SettingKeys.themeMode, _toStorageValue(mode));
  }

  static ThemeMode _fromStorageValue(String? value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  static String _toStorageValue(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
  }
}

final themeModeProvider = AsyncNotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
