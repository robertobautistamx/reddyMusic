import 'package:drift/drift.dart';

import '../../../features/wrapped/models/wrapped_models.dart';
import '../app_database.dart';
import '../tables/playback_events_table.dart';
import '../tables/tracks_table.dart';

part 'playback_events_dao.g.dart';

/// DAO encargado de registrar cada sesión de escucha para el módulo Wrapped
/// y mantener actualizado el contador `playCount` de cada canción.
@DriftAccessor(tables: [PlaybackEvents, Tracks])
class PlaybackEventsDao extends DatabaseAccessor<AppDatabase>
    with _$PlaybackEventsDaoMixin {
  PlaybackEventsDao(super.db);

  /// Registra una escucha válida en `playback_events` e incrementa `playCount`
  /// en `tracks` dentro de una sola transacción atómica.
  Future<void> recordPlaybackEvent({
    required String eventId,
    required String trackId,
    required DateTime playedAt,
    required int durationPlayedMs,
    required bool completed,
    required String deviceId,
    required String deviceType,
  }) async {
    await transaction(() async {
      await into(playbackEvents).insertOnConflictUpdate(
        PlaybackEventsCompanion.insert(
          eventId: eventId,
          trackId: trackId,
          playedAt: playedAt,
          localHour: playedAt.hour,
          durationPlayedMs: durationPlayedMs,
          completed: Value(completed),
          deviceId: deviceId,
          deviceType: deviceType,
        ),
      );

      await customUpdate(
        'UPDATE tracks SET play_count = play_count + 1, updated_at = ? WHERE id = ?',
        variables: [
          Variable.withDateTime(playedAt),
          Variable.withString(trackId),
        ],
        updates: {tracks},
      );
    });
  }

  /// Obtiene todos los eventos registrados ordenados del más reciente al más antiguo.
  Future<List<PlaybackEvent>> getAllEvents() {
    return (select(
      playbackEvents,
    )..orderBy([(t) => OrderingTerm.desc(t.playedAt)])).get();
  }

  /// Observa en tiempo real los eventos unidos a su canción dentro de un rango opcional.
  ///
  /// Alimenta el módulo Wrapped para Mes actual, Año seleccionado o Histórico total.
  Stream<List<PlaybackEventWithTrack>> watchEventsWithTracks({
    DateTime? startInclusive,
    DateTime? endExclusive,
  }) {
    final query = select(
      playbackEvents,
    ).join([innerJoin(tracks, tracks.id.equalsExp(playbackEvents.trackId))]);

    if (startInclusive != null) {
      query.where(playbackEvents.playedAt.isBiggerOrEqualValue(startInclusive));
    }
    if (endExclusive != null) {
      query.where(playbackEvents.playedAt.isSmallerThanValue(endExclusive));
    }

    query.orderBy([OrderingTerm.asc(playbackEvents.playedAt)]);

    return query.watch().map(
      (rows) => rows
          .map(
            (row) => PlaybackEventWithTrack(
              event: row.readTable(playbackEvents),
              track: row.readTable(tracks),
            ),
          )
          .toList(),
    );
  }

  /// Observa los años calendario que tienen al menos una reproducción registrada.
  Stream<List<int>> watchAvailableYears() {
    return select(playbackEvents).watch().map((events) {
      final years = <int>{DateTime.now().year};
      for (final event in events) {
        years.add(event.playedAt.toLocal().year);
      }
      final sorted = years.toList()..sort((a, b) => b.compareTo(a));
      return sorted;
    });
  }

  /// Elimina todo el historial de reproducciones y reinicia `playCount` en pistas.
  Future<void> clearAllHistory() async {
    await transaction(() async {
      await delete(playbackEvents).go();
      await customUpdate('UPDATE tracks SET play_count = 0', updates: {tracks});
    });
  }
}
