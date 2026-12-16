import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../../features/playlists/models/playlist_models.dart';
import '../app_database.dart';
import '../tables/playlists_table.dart';
import '../tables/tracks_table.dart';

part 'playlists_dao.g.dart';

/// DAO encargado de gestionar las playlists personalizadas, sus canciones,
/// portada personalizada, mosaicos de portadas, duplicación y exportación M3U8.
@DriftAccessor(tables: [Playlists, PlaylistTracks, Tracks])
class PlaylistsDao extends DatabaseAccessor<AppDatabase>
    with _$PlaylistsDaoMixin {
  PlaylistsDao(super.db);

  static const _uuid = Uuid();

  /// Observa todas las playlists con conteo, faltantes, duración y hasta 4 portadas.
  Stream<List<PlaylistSummary>> watchPlaylists() {
    const sql = '''
      SELECT
        p.id,
        p.name,
        p.description,
        p.custom_cover_path,
        p.created_at,
        p.updated_at,
        COUNT(pt.id) AS track_count,
        COALESCE(SUM(CASE WHEN t.is_missing = 1 OR t.file_path IS NULL THEN 1 ELSE 0 END), 0) AS missing_count,
        COALESCE(SUM(t.duration_ms), 0) AS total_duration_ms,
        (
          SELECT GROUP_CONCAT(sub.cover_path, '||')
          FROM (
            SELECT DISTINCT t2.cover_path
            FROM playlist_tracks pt2
            INNER JOIN tracks t2 ON t2.id = pt2.track_id
            WHERE pt2.playlist_id = p.id
              AND t2.cover_path IS NOT NULL
              AND t2.cover_path != ''
            ORDER BY pt2.position ASC
            LIMIT 4
          ) sub
        ) AS mosaic_covers
      FROM playlists p
      LEFT JOIN playlist_tracks pt ON pt.playlist_id = p.id
      LEFT JOIN tracks t ON t.id = pt.track_id
      GROUP BY p.id
      ORDER BY p.updated_at DESC, p.name COLLATE NOCASE ASC
    ''';

    return customSelect(
      sql,
      readsFrom: {playlists, playlistTracks, tracks},
    ).watch().map(
      (rows) => rows.map((row) {
        final customCover = row.readNullable<String>('custom_cover_path');
        final playlist = Playlist(
          id: row.read<String>('id'),
          name: row.read<String>('name'),
          description: row.read<String>('description'),
          customCoverPath: customCover,
          createdAt: row.read<DateTime>('created_at'),
          updatedAt: row.read<DateTime>('updated_at'),
        );
        final rawMosaic = row.readNullable<String>('mosaic_covers') ?? '';
        final mosaic = rawMosaic
            .split('||')
            .where((s) => s.trim().isNotEmpty)
            .toList(growable: false);
        final effectiveCover = (customCover != null && customCover.isNotEmpty)
            ? customCover
            : (mosaic.isNotEmpty ? mosaic.first : null);
        return PlaylistSummary(
          playlist: playlist,
          trackCount: row.read<int>('track_count'),
          missingCount: row.read<int>('missing_count'),
          totalDurationMs: row.read<int>('total_duration_ms'),
          coverPath: effectiveCover,
          mosaicCovers: mosaic,
        );
      }).toList(),
    );
  }

  /// Observa los metadatos de una playlist específica en tiempo real.
  Stream<Playlist?> watchPlaylistById(String playlistId) {
    return (select(
      playlists,
    )..where((p) => p.id.equals(playlistId))).watchSingleOrNull();
  }

  /// Observa todas las canciones de una playlist en su orden exacto (`position ASC`),
  /// incluyendo aquellas marcadas como "Archivo no encontrado".
  Stream<List<PlaylistTrackEntry>> watchPlaylistEntries(String playlistId) {
    final query =
        select(playlistTracks).join([
            innerJoin(tracks, tracks.id.equalsExp(playlistTracks.trackId)),
          ])
          ..where(playlistTracks.playlistId.equals(playlistId))
          ..orderBy([
            OrderingTerm.asc(playlistTracks.position),
            OrderingTerm.asc(playlistTracks.id),
          ]);

    return query.watch().map(
      (rows) => rows.map((row) {
        final entry = row.readTable(playlistTracks);
        final track = row.readTable(tracks);
        return PlaylistTrackEntry(
          entryId: entry.id,
          playlistId: entry.playlistId,
          position: entry.position,
          addedAt: entry.addedAt,
          track: track,
        );
      }).toList(),
    );
  }

  /// Crea una nueva playlist y devuelve su UUID.
  Future<String> createPlaylist({
    required String name,
    String description = '',
    String? customCoverPath,
  }) async {
    final id = _uuid.v4();
    final now = DateTime.now();

    await into(playlists).insert(
      PlaylistsCompanion.insert(
        id: id,
        name: name.trim(),
        description: Value(description.trim()),
        customCoverPath: Value(customCoverPath),
        createdAt: Value(now),
        updatedAt: Value(now),
      ),
    );
    return id;
  }

  /// Actualiza el nombre y la descripción de una playlist existente.
  Future<void> updatePlaylist({
    required String playlistId,
    required String name,
    required String description,
  }) async {
    await (update(playlists)..where((p) => p.id.equals(playlistId))).write(
      PlaylistsCompanion(
        name: Value(name.trim()),
        description: Value(description.trim()),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Asigna o limpia una portada personalizada para la playlist.
  Future<void> updateCustomCover({
    required String playlistId,
    String? coverPath,
  }) async {
    await (update(playlists)..where((p) => p.id.equals(playlistId))).write(
      PlaylistsCompanion(
        customCoverPath: Value(coverPath),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Duplica una playlist completa preservando el orden exacto de canciones.
  Future<String?> duplicatePlaylist(String sourcePlaylistId) async {
    final source = await (select(
      playlists,
    )..where((p) => p.id.equals(sourcePlaylistId))).getSingleOrNull();
    if (source == null) return null;

    final entries =
        await (select(playlistTracks)
              ..where((pt) => pt.playlistId.equals(sourcePlaylistId))
              ..orderBy([(pt) => OrderingTerm.asc(pt.position)]))
            .get();

    final newId = await createPlaylist(
      name: '${source.name} (copia)',
      description: source.description,
      customCoverPath: source.customCoverPath,
    );
    if (entries.isNotEmpty) {
      await addTracksToPlaylist(
        newId,
        entries.map((e) => e.trackId).toList(growable: false),
      );
    }
    return newId;
  }

  /// Elimina la playlist y, por clave foránea en cascada, sus entradas en `playlist_tracks`.
  Future<void> deletePlaylist(String playlistId) async {
    await (delete(playlists)..where((p) => p.id.equals(playlistId))).go();
  }

  /// Agrega una o varias canciones al final de la playlist conservando el orden.
  Future<void> addTracksToPlaylist(
    String playlistId,
    List<String> trackIds,
  ) async {
    if (trackIds.isEmpty) return;

    await transaction(() async {
      final existing =
          await (select(playlistTracks)
                ..where((pt) => pt.playlistId.equals(playlistId))
                ..orderBy([(pt) => OrderingTerm.desc(pt.position)])
                ..limit(1))
              .get();

      var nextPosition = existing.isEmpty ? 0 : existing.first.position + 1;
      final now = DateTime.now();

      await batch((b) {
        for (final trackId in trackIds) {
          b.insert(
            playlistTracks,
            PlaylistTracksCompanion.insert(
              playlistId: playlistId,
              trackId: trackId,
              position: nextPosition++,
              addedAt: Value(now),
            ),
          );
        }
      });

      await (update(playlists)..where((p) => p.id.equals(playlistId))).write(
        PlaylistsCompanion(updatedAt: Value(now)),
      );
    });
  }

  /// Quita una entrada específica y reindexa las posiciones (`0, 1, 2...`).
  Future<void> removeEntryFromPlaylist({
    required String playlistId,
    required int entryId,
  }) async {
    await transaction(() async {
      await (delete(playlistTracks)..where((pt) => pt.id.equals(entryId))).go();
      await _reindexPositions(playlistId);
      await (update(playlists)..where((p) => p.id.equals(playlistId))).write(
        PlaylistsCompanion(updatedAt: Value(DateTime.now())),
      );
    });
  }

  /// Reordena una canción dentro de la playlist (recibe índices ya ajustados
  /// tal como entrega `onReorderItem`) y persiste las posiciones exactas en SQLite.
  Future<void> reorderEntries({
    required String playlistId,
    required int oldIndex,
    required int newIndex,
  }) async {
    await transaction(() async {
      final rows =
          await (select(playlistTracks)
                ..where((pt) => pt.playlistId.equals(playlistId))
                ..orderBy([
                  (pt) => OrderingTerm.asc(pt.position),
                  (pt) => OrderingTerm.asc(pt.id),
                ]))
              .get();

      if (oldIndex < 0 ||
          oldIndex >= rows.length ||
          newIndex < 0 ||
          newIndex >= rows.length ||
          oldIndex == newIndex) {
        return;
      }

      final reordered = List<PlaylistTrack>.of(rows);
      final moved = reordered.removeAt(oldIndex);
      reordered.insert(newIndex, moved);

      await batch((b) {
        for (var i = 0; i < reordered.length; i++) {
          b.update(
            playlistTracks,
            PlaylistTracksCompanion(position: Value(i)),
            where: (pt) => pt.id.equals(reordered[i].id),
          );
        }
      });

      await (update(playlists)..where((p) => p.id.equals(playlistId))).write(
        PlaylistsCompanion(updatedAt: Value(DateTime.now())),
      );
    });
  }

  /// Genera el contenido estándar M3U8 de una playlist para exportarla.
  Future<String> buildM3u8Content(String playlistId) async {
    final entries = await watchPlaylistEntries(playlistId).first;
    final buffer = StringBuffer('#EXTM3U\n');
    for (final entry in entries) {
      final secs = (entry.track.durationMs / 1000).round();
      buffer.writeln(
        '#EXTINF:$secs,${entry.track.artist} - ${entry.track.title}',
      );
      buffer.writeln(entry.track.filePath ?? entry.track.title);
    }
    return buffer.toString();
  }

  static const int _maxM3u8Bytes = 5 * 1024 * 1024;
  static const int _maxM3u8Lines = 25000;

  Future<({String playlistId, int matched, int unmatched})> importM3u8File(
    String filePath,
  ) async {
    final file = File(filePath);
    if (!await file.exists()) {
      throw const FormatException('El archivo de playlist no existe.');
    }
    final size = await file.length();
    if (size > _maxM3u8Bytes) {
      throw const FormatException(
        'El archivo de playlist supera el límite permitido (5 MB).',
      );
    }
    final raw = await file.readAsString();
    final lines = raw
        .split(RegExp(r'\r?\n'))
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .take(_maxM3u8Lines)
        .toList();

    final allTracks = await select(tracks).get();
    final byPath = <String, Track>{};
    final byBase = <String, Track>{};
    for (final t in allTracks) {
      final fp = t.filePath;
      if (fp != null && fp.isNotEmpty) {
        byPath[fp.toLowerCase()] = t;
        byBase[p.basename(fp).toLowerCase()] = t;
      }
    }

    final matchedIds = <String>[];
    var unmatched = 0;
    for (final line in lines) {
      final normalized = line.toLowerCase();
      final match =
          byPath[normalized] ?? byBase[p.basename(line).toLowerCase()];
      if (match != null) {
        matchedIds.add(match.id);
      } else {
        unmatched++;
      }
    }

    final rawName = p.basenameWithoutExtension(filePath).trim();
    final name = rawName.length > 120 ? rawName.substring(0, 120) : rawName;
    final id = await createPlaylist(
      name: name.isEmpty ? 'Playlist importada' : name,
      description: 'Importada desde ${p.basename(filePath)}',
    );
    if (matchedIds.isNotEmpty) {
      await addTracksToPlaylist(id, matchedIds);
    }
    return (playlistId: id, matched: matchedIds.length, unmatched: unmatched);
  }

  /// Reindexa secuencialmente las posiciones (`0..N-1`) de una playlist.
  Future<void> _reindexPositions(String playlistId) async {
    final rows =
        await (select(playlistTracks)
              ..where((pt) => pt.playlistId.equals(playlistId))
              ..orderBy([
                (pt) => OrderingTerm.asc(pt.position),
                (pt) => OrderingTerm.asc(pt.id),
              ]))
            .get();

    await batch((b) {
      for (var i = 0; i < rows.length; i++) {
        if (rows[i].position != i) {
          b.update(
            playlistTracks,
            PlaylistTracksCompanion(position: Value(i)),
            where: (pt) => pt.id.equals(rows[i].id),
          );
        }
      }
    });
  }
}
