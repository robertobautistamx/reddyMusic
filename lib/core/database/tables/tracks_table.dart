import 'package:drift/drift.dart';

/// Catálogo local de canciones indexadas en Reddy Music.
///
/// Diseño clave para portabilidad PC <-> Celular:
/// - Usa [id] (UUID v4) como identificador lógico estable.
/// - Guarda [partialHash], [fileName] y [fileSize] para poder revincular una
///   canción al importar un backup aunque su ruta cambie entre Windows y Android.
/// - Las carátulas se almacenan como archivos en disco; aquí solo guardamos
///   [coverPath] (nunca blobs pesados dentro de SQLite).
@TableIndex(name: 'idx_tracks_title', columns: {#title})
@TableIndex(name: 'idx_tracks_artist', columns: {#artist})
@TableIndex(name: 'idx_tracks_album', columns: {#album})
@TableIndex(name: 'idx_tracks_partial_hash', columns: {#partialHash})
class Tracks extends Table {
  /// Identificador único universal (UUID v4) de la pista.
  TextColumn get id => text()();

  /// Ruta absoluta al archivo de audio en este dispositivo.
  /// Puede ser null si la pista llegó por un backup y aún falta revincularla.
  TextColumn get filePath => text().nullable().unique()();

  /// Nombre base del archivo (ej. "01 - Cancion.flac"), útil para revincular.
  TextColumn get fileName => text()();

  /// Tamaño del archivo en bytes.
  IntColumn get fileSize => integer().withDefault(const Constant(0))();

  /// Huella digital parcial (hash rápido de bloques del archivo) usada para
  /// identificar la misma canción entre distintos dispositivos sin duplicarla.
  TextColumn get partialHash => text().nullable()();

  /// Indica si el archivo ya no existe en disco o está pendiente de revincular.
  /// Permite mostrar "Archivo no encontrado" en playlists sin borrar la pista.
  BoolColumn get isMissing => boolean().withDefault(const Constant(false))();

  // --- Metadatos musicales ---

  /// Título de la canción (si no existe etiqueta, se usa el nombre del archivo).
  TextColumn get title => text()();

  /// Nombre del artista principal.
  TextColumn get artist =>
      text().withDefault(const Constant('Artista desconocido'))();

  /// Nombre del álbum al que pertenece.
  TextColumn get album =>
      text().withDefault(const Constant('Álbum desconocido'))();

  /// Artista del álbum (útil para álbumes recopilatorios).
  TextColumn get albumArtist => text().nullable()();

  /// Género musical (usado también en las estadísticas del Wrapped).
  TextColumn get genre => text().nullable()();

  /// Número de pista dentro del álbum.
  IntColumn get trackNumber => integer().nullable()();

  /// Número de disco (en álbumes dobles o múltiples).
  IntColumn get discNumber => integer().nullable()();

  /// Año de lanzamiento.
  IntColumn get year => integer().nullable()();

  /// Duración total en milisegundos.
  IntColumn get durationMs => integer().withDefault(const Constant(0))();

  /// Bitrate del archivo (bps) cuando los metadatos lo reportan.
  IntColumn get bitrate => integer().nullable()();

  /// Frecuencia de muestreo en Hz (ej. 44100, 48000, 96000).
  IntColumn get sampleRate => integer().nullable()();

  /// Letras integradas en los metadatos del archivo (si existen).
  TextColumn get embeddedLyrics => text().nullable()();

  /// Última fecha de modificación física del archivo en disco.
  DateTimeColumn get fileModifiedAt => dateTime().nullable()();

  /// Ruta local a la carátula en caché en disco (o null si no tiene portada).
  TextColumn get coverPath => text().nullable()();

  // --- Estado del usuario ---

  /// Marca si la canción está en Favoritos.
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();

  /// Contador rápido de reproducciones totales.
  IntColumn get playCount => integer().withDefault(const Constant(0))();

  /// Fecha en que la canción se incorporó a la biblioteca.
  DateTimeColumn get addedAt => dateTime().withDefault(currentDateAndTime)();

  /// Última actualización de metadatos o estado.
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  Set<Column<Object>> get primaryKey => {id};
}
