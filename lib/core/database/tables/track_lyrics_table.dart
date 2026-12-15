import 'package:drift/drift.dart';

import 'tracks_table.dart';

/// Letras personalizadas, importadas o editadas por el usuario (LRC o TXT).
class TrackLyrics extends Table {
  TextColumn get trackId =>
      text().references(Tracks, #id, onDelete: KeyAction.cascade)();

  /// Contenido completo de la letra (LRC con marcas de tiempo o texto plano).
  TextColumn get content => text()();

  /// Indica si el contenido contiene marcas temporales sincronizadas `[mm:ss.xx]`.
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();

  /// Ajuste manual de sincronización en milisegundos (positivo o negativo).
  IntColumn get offsetMs => integer().withDefault(const Constant(0))();

  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {trackId};
}
