import 'package:drift/drift.dart';

/// Carpetas excluidas explícitamente del escaneo de música local
/// (ej. grabaciones de llamadas, notas de voz o tonos).
class ExcludedFolders extends Table {
  IntColumn get id => integer().autoIncrement()();

  TextColumn get path => text().unique()();

  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
}
