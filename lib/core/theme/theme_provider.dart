import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/daos/settings_dao.dart';
import '../database/database_provider.dart';

/// Controlador de estado (Riverpod 3) para el tema de la aplicación.
///
/// Al iniciar, consulta en SQLite cuál fue la última preferencia guardada
/// ('system', 'light' o 'dark'). Cada vez que el usuario cambia el tema,
/// actualiza la interfaz al instante y guarda el cambio en SQLite.
class ThemeModeNotifier extends AsyncNotifier<ThemeMode> {
  @override
  Future<ThemeMode> build() async {
    final settingsDao = ref.watch(settingsDaoProvider);
    final savedValue = await settingsDao.getValue(SettingKeys.themeMode);
    return _fromStorageValue(savedValue);
  }

  /// Cambia el modo de tema y lo persiste en la tabla `app_settings`.
  Future<void> setThemeMode(ThemeMode mode) async {
    // Actualización optimista para que el cambio visual sea inmediato.
    state = AsyncData(mode);

    final settingsDao = ref.read(settingsDaoProvider);
    await settingsDao.setValue(SettingKeys.themeMode, _toStorageValue(mode));
  }

  /// Convierte el texto almacenado en SQLite al enum [ThemeMode] de Flutter.
  static ThemeMode _fromStorageValue(String? value) {
    return switch (value) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  /// Convierte un [ThemeMode] a una cadena segura para SQLite y backups.
  static String _toStorageValue(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
  }
}

/// Provider global del tema activo de Reddy Music.
final themeModeProvider = AsyncNotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
