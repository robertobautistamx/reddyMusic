import 'package:drift/drift.dart';

import 'tracks_table.dart';

/// Listas de reproducción personalizadas creadas por el usuario.
class Playlists extends Table {
  /// Identificador único universal (UUID v4) para conservar identidad en backups.
  TextColumn get id => text()();

  /// Nombre visible de la playlist.
  TextColumn get name => text()();

  /// Descripción opcional escrita por el usuario.
  TextColumn get description => text().withDefault(const Constant(''))();

  /// Ruta local a una portada personalizada elegida por el usuario (opcional).
  TextColumn get customCoverPath => text().nullable()();

  /// Fecha de creación de la playlist.
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();

  /// Última fecha de modificación (nombre, descripción u orden de canciones).
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Tabla intermedia que relaciona cada [Playlists] con sus [Tracks] en orden.
///
/// La columna [position] conserva la posición exacta al arrastrar y soltar.
@TableIndex(
  name: 'idx_playlist_tracks_order',
  columns: {#playlistId, #position},
)
class PlaylistTracks extends Table {
  /// ID autoincremental de la entrada dentro de la playlist.
  IntColumn get id => integer().autoIncrement()();

  /// Playlist a la que pertenece esta entrada (se borra en cascada).
  TextColumn get playlistId =>
      text().references(Playlists, #id, onDelete: KeyAction.cascade)();

  /// Canción referenciada (si falta el archivo, la fila en Tracks sigue
  /// existiendo con isMissing = true para no perder la canción en la playlist).
  TextColumn get trackId =>
      text().references(Tracks, #id, onDelete: KeyAction.cascade)();

  /// Posición exacta dentro de la playlist (0, 1, 2...).
  IntColumn get position => integer()();

  /// Fecha en que se añadió la canción a esta playlist.
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();
}
