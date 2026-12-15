import 'package:drift/drift.dart';

/// Preferencias persistentes de la aplicación en formato clave-valor.
///
/// Ejemplos de claves:
/// - `theme_mode`: 'system' | 'light' | 'dark'
/// - `device_id`: UUID único de esta instalación (usado en Wrapped y Backups)
class AppSettings extends Table {
  /// Clave única de la configuración.
  TextColumn get key => text()();

  /// Valor serializado como texto.
  TextColumn get value => text()();

  /// Fecha de la última modificación de esta preferencia.
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {key};
}
