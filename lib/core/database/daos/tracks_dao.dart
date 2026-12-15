import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../../../features/library/models/library_models.dart';
import '../app_database.dart';
import '../tables/playback_events_table.dart';
import '../tables/tracks_table.dart';

part 'tracks_dao.g.dart';

/// DAO encargado de consultar y sincronizar la tabla [Tracks].
///
/// Usa operaciones en lote (`batch`) para que indexar miles de canciones
/// ocurra en una sola transacción SQLite de alta velocidad.
@DriftAccessor(tables: [Tracks, PlaybackEvents])
class TracksDao extends DatabaseAccessor<AppDatabase> with _$TracksDaoMixin {
  TracksDao(super.db);

  /// Obtiene todas las canciones registradas (activas y marcadas como faltantes).
  ///
  /// El escáner usa esta lista para hacer escaneos incrementales: si un archivo
  /// no cambió de ruta ni de tamaño, evita releer sus metadatos y carátula.
  Future<List<Track>> getAllTracks() {
    return select(tracks).get();
  }

  /// Observa cuántas canciones activas (con archivo disponible) hay en la biblioteca.
  Stream<int> watchActiveTrackCount() {
    final countExp = tracks.id.count();
    final query = selectOnly(tracks)
      ..addColumns([countExp])
      ..where(tracks.isMissing.equals(false));
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  /// Observa cuántas canciones están marcadas como "Archivo no encontrado".
  Stream<int> watchMissingTrackCount() {
    final countExp = tracks.id.count();
    final query = selectOnly(tracks)
      ..addColumns([countExp])
      ..where(tracks.isMissing.equals(true));
    return query.watchSingle().map((row) => row.read(countExp) ?? 0);
  }

  /// Observa la lista completa de pistas pendientes de revincular (`isMissing = true`).
  Stream<List<Track>> watchMissingTracks() {
    return (select(tracks)
          ..where((t) => t.isMissing.equals(true) | t.filePath.isNull())
          ..orderBy([
            (t) => OrderingTerm.asc(t.title.lower()),
            (t) => OrderingTerm.asc(t.artist.lower()),
          ]))
        .watch();
  }

  /// Inserta o actualiza múltiples pistas en una sola transacción SQLite.
  Future<void> upsertScannedTracks(List<TracksCompanion> companions) async {
    if (companions.isEmpty) return;

    await batch((b) {
      b.insertAllOnConflictUpdate(tracks, companions);
    });
  }

  /// Marca como faltantes (`isMissing = true`) las pistas cuyos archivos ya no
  /// existen en disco, sin borrarlas para preservar playlists e historial Wrapped.
  Future<void> markTracksAsMissing(List<String> trackIds) async {
    if (trackIds.isEmpty) return;

    final now = DateTime.now();
    await (update(tracks)..where((t) => t.id.isIn(trackIds))).write(
      TracksCompanion(isMissing: const Value(true), updatedAt: Value(now)),
    );
  }

  /// Revincula y restaura pistas existentes cuando vuelven a encontrarse en disco.
  Future<void> relinkTracks(
    List<({String id, String filePath, String fileName, int fileSize})> updates,
  ) async {
    if (updates.isEmpty) return;

    final now = DateTime.now();
    await batch((b) {
      for (final item in updates) {
        b.update(
          tracks,
          TracksCompanion(
            filePath: Value(item.filePath),
            fileName: Value(item.fileName),
            fileSize: Value(item.fileSize),
            isMissing: const Value(false),
            updatedAt: Value(now),
          ),
          where: (t) => t.id.equals(item.id),
        );
      }
    });
  }

  // --- Consultas de la Biblioteca Musical (Fase 3) ---

  /// Observa las canciones disponibles con búsqueda instantánea en SQLite
  /// y ordenamiento personalizable (ascendente o descendente).
  Stream<List<Track>> watchLibraryTracks({
    String query = '',
    TrackSortOption sort = TrackSortOption.titleAsc,
    bool ascending = true,
    bool favoritesOnly = false,
  }) {
    final trimmed = query.trim();
    final stmt = select(tracks)
      ..where((t) {
        Expression<bool> predicate = t.isMissing.equals(false);

        if (favoritesOnly) {
          predicate = predicate & t.isFavorite.equals(true);
        }

        if (trimmed.isNotEmpty) {
          final pattern = '%$trimmed%';
          predicate =
              predicate &
              (t.title.like(pattern) |
                  t.artist.like(pattern) |
                  t.album.like(pattern));
        }

        return predicate;
      })
      ..orderBy(_orderingTermsFor(sort, ascending: ascending));

    return stmt.watch();
  }

  /// Observa todas las canciones activas (sin filtros) para motor de búsqueda
  /// inteligente, Inicio y detección de duplicados.
  Stream<List<Track>> watchAllActiveTracks() {
    return (select(tracks)
          ..where((t) => t.isMissing.equals(false))
          ..orderBy([(t) => OrderingTerm.asc(t.title.lower())]))
        .watch();
  }

  /// Observa canciones más reproducidas (playCount > 0).
  Stream<List<Track>> watchMostPlayedTracks({int limit = 50}) {
    return (select(tracks)
          ..where(
            (t) => t.isMissing.equals(false) & t.playCount.isBiggerThanValue(0),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.playCount),
            (t) => OrderingTerm.asc(t.title.lower()),
          ])
          ..limit(limit))
        .watch();
  }

  /// Observa canciones que nunca han sido reproducidas (`playCount == 0`).
  Stream<List<Track>> watchNeverPlayedTracks() {
    return (select(tracks)
          ..where((t) => t.isMissing.equals(false) & t.playCount.equals(0))
          ..orderBy([
            (t) => OrderingTerm.desc(t.addedAt),
            (t) => OrderingTerm.asc(t.title.lower()),
          ]))
        .watch();
  }

  /// Observa las canciones reproducidas más recientemente (sin duplicar pistas).
  Stream<List<Track>> watchRecentlyPlayedTracks({int limit = 25}) {
    final sql = '''
      SELECT t.*
      FROM tracks t
      INNER JOIN (
        SELECT track_id, MAX(played_at) AS last_played
        FROM playback_events
        GROUP BY track_id
      ) e ON e.track_id = t.id
      WHERE t.is_missing = 0
      ORDER BY e.last_played DESC
      LIMIT ?
    ''';

    return customSelect(
      sql,
      variables: [Variable.withInt(limit)],
      readsFrom: {tracks, playbackEvents},
    ).watch().asyncMap((rows) => Future.wait(rows.map(tracks.mapFromRow)));
  }

  /// Observa canciones reproducidas en los últimos [days] días.
  Stream<List<Track>> watchPlayedInLastDays(int days, {int limit = 50}) {
    final cutoff = DateTime.now().subtract(Duration(days: days));
    final sql = '''
      SELECT t.*
      FROM tracks t
      INNER JOIN (
        SELECT track_id, MAX(played_at) AS last_played
        FROM playback_events
        WHERE played_at >= ?
        GROUP BY track_id
      ) e ON e.track_id = t.id
      WHERE t.is_missing = 0
      ORDER BY e.last_played DESC
      LIMIT ?
    ''';

    return customSelect(
      sql,
      variables: [Variable.withDateTime(cutoff), Variable.withInt(limit)],
      readsFrom: {tracks, playbackEvents},
    ).watch().asyncMap((rows) => Future.wait(rows.map(tracks.mapFromRow)));
  }

  /// Observa canciones que fueron escuchadas antes pero no en los últimos 14 días.
  Stream<List<Track>> watchForgottenTracks({int limit = 25}) {
    final cutoff = DateTime.now().subtract(const Duration(days: 14));
    final sql = '''
      SELECT t.*
      FROM tracks t
      INNER JOIN (
        SELECT track_id, MAX(played_at) AS last_played
        FROM playback_events
        GROUP BY track_id
      ) e ON e.track_id = t.id
      WHERE t.is_missing = 0 AND e.last_played < ?
      ORDER BY e.last_played ASC
      LIMIT ?
    ''';

    return customSelect(
      sql,
      variables: [Variable.withDateTime(cutoff), Variable.withInt(limit)],
      readsFrom: {tracks, playbackEvents},
    ).watch().asyncMap((rows) => Future.wait(rows.map(tracks.mapFromRow)));
  }

  /// Agrupa canciones por género musical directamente en SQLite.
  Stream<List<GenreSummary>> watchGenres({String query = ''}) {
    final trimmed = query.trim();
    final sql = StringBuffer('''
      SELECT
        COALESCE(NULLIF(TRIM(genre), ''), 'Sin género') AS genre_label,
        COUNT(*) AS track_count,
        MAX(cover_path) AS cover_path
      FROM tracks
      WHERE is_missing = 0
    ''');
    final vars = <Variable<Object>>[];
    if (trimmed.isNotEmpty) {
      sql.write(" AND COALESCE(NULLIF(TRIM(genre), ''), 'Sin género') LIKE ?");
      vars.add(Variable.withString('%$trimmed%'));
    }
    sql.write(' GROUP BY genre_label ORDER BY genre_label COLLATE NOCASE ASC');

    return customSelect(
      sql.toString(),
      variables: vars,
      readsFrom: {tracks},
    ).watch().map(
      (rows) => rows
          .map(
            (r) => GenreSummary(
              genre: r.read<String>('genre_label'),
              trackCount: r.read<int>('track_count'),
              coverPath: r.readNullable<String>('cover_path'),
            ),
          )
          .toList(),
    );
  }

  /// Observa las canciones pertenecientes a un género específico.
  Stream<List<Track>> watchTracksByGenre(String genreLabel) {
    if (genreLabel == 'Sin género') {
      return (select(tracks)
            ..where(
              (t) =>
                  t.isMissing.equals(false) &
                  (t.genre.isNull() | t.genre.equals('')),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.title.lower())]))
          .watch();
    }
    return (select(tracks)
          ..where((t) => t.isMissing.equals(false) & t.genre.equals(genreLabel))
          ..orderBy([
            (t) => OrderingTerm.asc(t.artist.lower()),
            (t) => OrderingTerm.asc(t.title.lower()),
          ]))
        .watch();
  }

  /// Agrupa canciones activas por su carpeta padre en disco.
  Stream<List<FolderSummary>> watchTrackFolders({String query = ''}) {
    final trimmed = query.trim().toLowerCase();
    return watchAllActiveTracks().map((all) {
      final groups = <String, List<Track>>{};
      for (final track in all) {
        final path = track.filePath;
        if (path == null || path.isEmpty) continue;
        final dir = p.dirname(path);
        groups.putIfAbsent(dir, () => []).add(track);
      }
      final result =
          groups.entries
              .map((e) {
                final cover = e.value
                    .map((t) => t.coverPath)
                    .firstWhere(
                      (c) => c != null && c.isNotEmpty,
                      orElse: () => null,
                    );
                final name = p.basename(e.key);
                return FolderSummary(
                  folderPath: e.key,
                  folderName: name.isEmpty ? e.key : name,
                  trackCount: e.value.length,
                  coverPath: cover,
                );
              })
              .where(
                (f) =>
                    trimmed.isEmpty ||
                    f.folderName.toLowerCase().contains(trimmed) ||
                    f.folderPath.toLowerCase().contains(trimmed),
              )
              .toList()
            ..sort(
              (a, b) => a.folderName.toLowerCase().compareTo(
                b.folderName.toLowerCase(),
              ),
            );
      return result;
    });
  }

  /// Observa las canciones ubicadas directamente en [folderPath].
  Stream<List<Track>> watchTracksByFolder(String folderPath) {
    final normalized = p.normalize(folderPath).toLowerCase();
    return watchAllActiveTracks().map(
      (all) => all.where((t) {
        final fp = t.filePath;
        if (fp == null) return false;
        return p.normalize(p.dirname(fp)).toLowerCase() == normalized;
      }).toList(),
    );
  }

  /// Detecta posibles duplicados (mismo `partialHash` o mismo título+artista)
  /// sin eliminarlos automáticamente.
  Future<List<List<Track>>> findPotentialDuplicates() async {
    final active = await (select(
      tracks,
    )..where((t) => t.isMissing.equals(false))).get();

    final groups = <String, List<Track>>{};
    for (final track in active) {
      final key = (track.partialHash != null && track.partialHash!.isNotEmpty)
          ? 'h:${track.partialHash}'
          : 'm:${track.title.trim().toLowerCase()}|${track.artist.trim().toLowerCase()}';
      groups.putIfAbsent(key, () => []).add(track);
    }

    return groups.values.where((list) => list.length > 1).toList();
  }

  /// Elimina una pista de la base de datos (usado tras confirmar borrado físico).
  Future<void> deleteTrackById(String trackId) async {
    await (delete(tracks)..where((t) => t.id.equals(trackId))).go();
  }

  /// Observa canciones recién agregadas (las más nuevas primero) con filtro opcional.
  Stream<List<Track>> watchRecentTracks({String query = '', int limit = 100}) {
    final trimmed = query.trim();
    final stmt = select(tracks)
      ..where((t) {
        Expression<bool> predicate = t.isMissing.equals(false);
        if (trimmed.isNotEmpty) {
          final pattern = '%$trimmed%';
          predicate =
              predicate &
              (t.title.like(pattern) |
                  t.artist.like(pattern) |
                  t.album.like(pattern));
        }
        return predicate;
      })
      ..orderBy([
        (t) => OrderingTerm.desc(t.addedAt),
        (t) => OrderingTerm.asc(t.title.lower()),
      ])
      ..limit(limit);

    return stmt.watch();
  }

  /// Agrupa canciones por álbum directamente en SQLite para máximo rendimiento.
  Stream<List<AlbumSummary>> watchAlbums({String query = ''}) {
    final trimmed = query.trim();
    final hasQuery = trimmed.isNotEmpty;
    final pattern = '%$trimmed%';

    final sql = StringBuffer('''
      SELECT
        album,
        COALESCE(NULLIF(MAX(album_artist), ''), MAX(artist)) AS display_artist,
        COUNT(*) AS track_count,
        COALESCE(SUM(duration_ms), 0) AS total_duration_ms,
        MAX(cover_path) AS cover_path,
        MAX(year) AS year
      FROM tracks
      WHERE is_missing = 0
    ''');

    final variables = <Variable<Object>>[];
    if (hasQuery) {
      sql.write(
        ' AND (album LIKE ? OR artist LIKE ? OR COALESCE(album_artist, \'\') LIKE ?)',
      );
      variables.addAll([
        Variable.withString(pattern),
        Variable.withString(pattern),
        Variable.withString(pattern),
      ]);
    }

    sql.write('''
      GROUP BY album
      ORDER BY album COLLATE NOCASE ASC
    ''');

    return customSelect(
      sql.toString(),
      variables: variables,
      readsFrom: {tracks},
    ).watch().map(
      (rows) => rows
          .map(
            (row) => AlbumSummary(
              album: row.read<String>('album'),
              artist: row.read<String>('display_artist'),
              trackCount: row.read<int>('track_count'),
              totalDurationMs: row.read<int>('total_duration_ms'),
              coverPath: row.readNullable<String>('cover_path'),
              year: row.readNullable<int>('year'),
            ),
          )
          .toList(),
    );
  }

  /// Agrupa canciones por artista directamente en SQLite.
  Stream<List<ArtistSummary>> watchArtists({String query = ''}) {
    final trimmed = query.trim();
    final hasQuery = trimmed.isNotEmpty;
    final pattern = '%$trimmed%';

    final sql = StringBuffer('''
      SELECT
        artist,
        COUNT(*) AS track_count,
        COUNT(DISTINCT album) AS album_count,
        MAX(cover_path) AS cover_path
      FROM tracks
      WHERE is_missing = 0
    ''');

    final variables = <Variable<Object>>[];
    if (hasQuery) {
      sql.write(' AND artist LIKE ?');
      variables.add(Variable.withString(pattern));
    }

    sql.write('''
      GROUP BY artist
      ORDER BY artist COLLATE NOCASE ASC
    ''');

    return customSelect(
      sql.toString(),
      variables: variables,
      readsFrom: {tracks},
    ).watch().map(
      (rows) => rows
          .map(
            (row) => ArtistSummary(
              artist: row.read<String>('artist'),
              trackCount: row.read<int>('track_count'),
              albumCount: row.read<int>('album_count'),
              coverPath: row.readNullable<String>('cover_path'),
            ),
          )
          .toList(),
    );
  }

  /// Observa las canciones de un álbum ordenadas por disco y número de pista.
  Stream<List<Track>> watchTracksByAlbum(String albumName) {
    return (select(tracks)
          ..where((t) => t.isMissing.equals(false) & t.album.equals(albumName))
          ..orderBy([
            (t) => OrderingTerm.asc(t.discNumber),
            (t) => OrderingTerm.asc(t.trackNumber),
            (t) => OrderingTerm.asc(t.title.lower()),
          ]))
        .watch();
  }

  /// Observa todas las canciones de un artista agrupadas por álbum y pista.
  Stream<List<Track>> watchTracksByArtist(String artistName) {
    return (select(tracks)
          ..where(
            (t) => t.isMissing.equals(false) & t.artist.equals(artistName),
          )
          ..orderBy([
            (t) => OrderingTerm.asc(t.album.lower()),
            (t) => OrderingTerm.asc(t.discNumber),
            (t) => OrderingTerm.asc(t.trackNumber),
            (t) => OrderingTerm.asc(t.title.lower()),
          ]))
        .watch();
  }

  /// Marca o desmarca una canción como favorita en SQLite.
  Future<void> setFavorite(String trackId, {required bool isFavorite}) async {
    await (update(tracks)..where((t) => t.id.equals(trackId))).write(
      TracksCompanion(
        isFavorite: Value(isFavorite),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Traduce una [TrackSortOption] + dirección en términos de ordenamiento SQL de Drift.
  List<OrderingTerm Function($TracksTable)> _orderingTermsFor(
    TrackSortOption sort, {
    bool ascending = true,
  }) {
    OrderingTerm dir(Expression<Object> expr, {bool invert = false}) {
      final useAsc = invert ? !ascending : ascending;
      return useAsc ? OrderingTerm.asc(expr) : OrderingTerm.desc(expr);
    }

    return switch (sort) {
      TrackSortOption.titleAsc => [
        (t) => dir(t.title.lower()),
        (t) => OrderingTerm.asc(t.artist.lower()),
      ],
      TrackSortOption.titleDesc => [
        (t) => dir(t.title.lower(), invert: true),
        (t) => OrderingTerm.asc(t.artist.lower()),
      ],
      TrackSortOption.artistAsc => [
        (t) => dir(t.artist.lower()),
        (t) => OrderingTerm.asc(t.album.lower()),
        (t) => OrderingTerm.asc(t.trackNumber),
        (t) => OrderingTerm.asc(t.title.lower()),
      ],
      TrackSortOption.albumAsc => [
        (t) => dir(t.album.lower()),
        (t) => OrderingTerm.asc(t.discNumber),
        (t) => OrderingTerm.asc(t.trackNumber),
        (t) => OrderingTerm.asc(t.title.lower()),
      ],
      TrackSortOption.durationDesc => [
        (t) => dir(t.durationMs, invert: true),
        (t) => OrderingTerm.asc(t.title.lower()),
      ],
      TrackSortOption.addedAtDesc => [
        (t) => dir(t.addedAt, invert: true),
        (t) => OrderingTerm.asc(t.title.lower()),
      ],
      TrackSortOption.modifiedAtDesc => [
        (t) => dir(t.fileModifiedAt, invert: true),
        (t) => OrderingTerm.asc(t.title.lower()),
      ],
      TrackSortOption.fileSizeDesc => [
        (t) => dir(t.fileSize, invert: true),
        (t) => OrderingTerm.asc(t.title.lower()),
      ],
      TrackSortOption.playCountDesc => [
        (t) => dir(t.playCount, invert: true),
        (t) => OrderingTerm.asc(t.title.lower()),
      ],
    };
  }
}
