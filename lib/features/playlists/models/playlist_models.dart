import '../../../core/database/app_database.dart';

/// Resumen de una playlist para la lista principal (calculado en SQLite).
class PlaylistSummary {
  const PlaylistSummary({
    required this.playlist,
    required this.trackCount,
    required this.missingCount,
    required this.totalDurationMs,
    this.coverPath,
    this.mosaicCovers = const [],
  });

  final Playlist playlist;
  final int trackCount;
  final int missingCount;
  final int totalDurationMs;
  final String? coverPath;
  final List<String> mosaicCovers;
}

/// Entrada individual de una playlist: une la fila de `PlaylistTracks`
/// (posición exacta) con los metadatos completos de `Tracks`.
class PlaylistTrackEntry {
  const PlaylistTrackEntry({
    required this.entryId,
    required this.playlistId,
    required this.position,
    required this.addedAt,
    required this.track,
  });

  final int entryId;
  final String playlistId;
  final int position;
  final DateTime addedAt;
  final Track track;

  /// Verdadero cuando el archivo local ya no existe o falta revincularlo.
  bool get isFileMissing =>
      track.isMissing || track.filePath == null || track.filePath!.isEmpty;
}

/// 7 playlists inteligentes generadas 100 % localmente desde SQLite.
enum SmartPlaylistType {
  favorites('Mis favoritas', 'Todas las canciones marcadas con corazón'),
  top50(
    'Mis 50 más escuchadas',
    'Tus pistas con mayor número de reproducciones',
  ),
  recentlyAdded(
    'Recién agregadas',
    'Las incorporaciones más nuevas a tu biblioteca',
  ),
  playedThisWeek(
    'Escuchadas esta semana',
    'Lo que más ha sonado en los últimos 7 días',
  ),
  forgotten(
    'Canciones olvidadas',
    'Temas que escuchaste antes pero hace más de 30 días no suenan',
  ),
  neverPlayed(
    'Nunca escuchadas',
    'Joyas de tu biblioteca que aún no has reproducido',
  ),
  dailyMix(
    'Mezcla diaria',
    'Selección equilibrada que cambia cada día según tu biblioteca',
  );

  const SmartPlaylistType(this.title, this.subtitle);

  final String title;
  final String subtitle;
}
