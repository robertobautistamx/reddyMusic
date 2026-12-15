import 'package:drift/drift.dart';

import '../app_database.dart';
import '../tables/track_lyrics_table.dart';

part 'lyrics_dao.g.dart';

/// DAO encargado de persistir letras personalizadas, importadas o editadas.
@DriftAccessor(tables: [TrackLyrics])
class LyricsDao extends DatabaseAccessor<AppDatabase> with _$LyricsDaoMixin {
  LyricsDao(super.db);

  /// Observa en vivo la letra guardada en SQLite para una pista específica.
  Stream<TrackLyric?> watchForTrack(String trackId) {
    return (select(
      trackLyrics,
    )..where((t) => t.trackId.equals(trackId))).watchSingleOrNull();
  }

  /// Obtiene la letra almacenada para una pista (o `null`).
  Future<TrackLyric?> getForTrack(String trackId) {
    return (select(
      trackLyrics,
    )..where((t) => t.trackId.equals(trackId))).getSingleOrNull();
  }

  /// Guarda o actualiza la letra de una canción y su desplazamiento temporal.
  Future<void> saveLyrics({
    required String trackId,
    required String content,
    required bool isSynced,
    int offsetMs = 0,
  }) async {
    await into(trackLyrics).insertOnConflictUpdate(
      TrackLyricsCompanion(
        trackId: Value(trackId),
        content: Value(content),
        isSynced: Value(isSynced),
        offsetMs: Value(offsetMs),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Actualiza únicamente el ajuste de sincronización (`offsetMs`).
  Future<void> updateOffset(String trackId, int offsetMs) async {
    await (update(trackLyrics)..where((t) => t.trackId.equals(trackId))).write(
      TrackLyricsCompanion(
        offsetMs: Value(offsetMs),
        updatedAt: Value(DateTime.now()),
      ),
    );
  }

  /// Elimina la letra personalizada guardada para volver a la letra original o vacía.
  Future<void> deleteForTrack(String trackId) async {
    await (delete(trackLyrics)..where((t) => t.trackId.equals(trackId))).go();
  }
}
