import '../../../core/database/app_database.dart';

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

  bool get isFileMissing =>
      track.isMissing || track.filePath == null || track.filePath!.isEmpty;
}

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
  ),
  shortTrip(
    'Viaje corto (30 min)',
    'Selección automática de ~30 minutos lista para cualquier trayecto',
  ),
  addedThisMonth(
    'Agregadas este mes',
    'Canciones incorporadas a tu dispositivo en los últimos 30 días',
  ),
  forgottenFavorites(
    'Favoritas sin escuchar',
    'Tus canciones con corazón que llevan tiempo sin reproducirse',
  );

  const SmartPlaylistType(this.title, this.subtitle);

  final String title;
  final String subtitle;
}
