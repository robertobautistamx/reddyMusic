import 'package:drift/drift.dart';

/// Temas visuales personalizados guardados con nombre por el usuario.
class CustomThemes extends Table {
  TextColumn get id => text()();

  TextColumn get name => text()();

  /// Configuración serializada en JSON validado del tema personalizado.
  TextColumn get configJson => text()();

  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
