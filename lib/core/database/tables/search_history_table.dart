import 'package:drift/drift.dart';

/// Historial local de búsquedas recientes realizadas por el usuario.
class SearchHistory extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Texto exacto buscado (único para actualizar fecha si se repite).
  TextColumn get query => text().unique()();

  /// Fecha y hora de la última vez que se buscó este término.
  DateTimeColumn get searchedAt => dateTime().withDefault(currentDateAndTime)();
}
