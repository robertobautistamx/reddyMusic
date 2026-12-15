import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../app_database.dart';
import '../tables/app_settings_table.dart';

part 'settings_dao.g.dart';

/// Claves estándar almacenadas en la tabla [AppSettings].
abstract final class SettingKeys {
  /// Modo de tema visual: 'system', 'light' o 'dark'.
  static const String themeMode = 'theme_mode';

  /// Identificador único (UUID v4) de este dispositivo/instalación.
  static const String deviceId = 'device_id';
}

/// DAO (Data Access Object) encargado de leer y guardar las preferencias
/// de Reddy Music en SQLite.
@DriftAccessor(tables: [AppSettings])
class SettingsDao extends DatabaseAccessor<AppDatabase>
    with _$SettingsDaoMixin {
  SettingsDao(super.db);

  static const _uuid = Uuid();

  /// Obtiene el valor actual de una clave, o `null` si todavía no existe.
  Future<String?> getValue(String key) async {
    final row = await (select(
      appSettings,
    )..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.value;
  }

  /// Escucha en tiempo real cualquier cambio en el valor de una clave.
  ///
  /// Drift notificará automáticamente a los widgets/providers cuando cambie.
  Stream<String?> watchValue(String key) {
    return (select(appSettings)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((row) => row?.value);
  }

  /// Inserta o actualiza una preferencia en SQLite.
  Future<void> setValue(String key, String value) async {
    await into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion(
        key: Value(key),
        value: Value(value),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Devuelve el UUID persistente de este dispositivo.
  ///
  /// Si es la primera vez que se abre la app, genera uno nuevo y lo guarda.
  /// Este ID identifica de qué equipo provienen las escuchas en el Wrapped
  /// y en los backups portables PC <-> Celular.
  Future<String> getOrCreateDeviceId() async {
    final existing = await getValue(SettingKeys.deviceId);
    if (existing != null && existing.isNotEmpty) {
      return existing;
    }

    final newId = _uuid.v4();
    await setValue(SettingKeys.deviceId, newId);
    return newId;
  }
}
