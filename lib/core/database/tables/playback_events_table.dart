import 'package:drift/drift.dart';

import 'tracks_table.dart';

/// Historial local de reproducciones que alimenta el módulo "Wrapped".
///
/// Cada escucha genera un [eventId] único (UUID v4). Esto permite fusionar
/// backups de PC y Celular en el futuro sin duplicar ninguna reproducción.
@TableIndex(name: 'idx_playback_events_played_at', columns: {#playedAt})
@TableIndex(name: 'idx_playback_events_track', columns: {#trackId})
class PlaybackEvents extends Table {
  /// Identificador único universal (UUID v4) del evento de reproducción.
  TextColumn get eventId => text()();

  /// Canción que se escuchó.
  TextColumn get trackId =>
      text().references(Tracks, #id, onDelete: KeyAction.cascade)();

  /// Fecha y hora exacta en que ocurrió la reproducción.
  DateTimeColumn get playedAt => dateTime()();

  /// Hora local (0 a 23) al momento de escuchar la canción.
  /// Se guarda explícitamente para calcular el horario habitual (mañanero,
  /// de tarde o nocturno) de forma exacta incluso tras importar backups.
  IntColumn get localHour => integer()();

  /// Milisegundos realmente reproducidos en esta sesión.
  IntColumn get durationPlayedMs => integer()();

  /// Indica si la reproducción superó el umbral para contar como escucha válida.
  BoolColumn get completed => boolean().withDefault(const Constant(true))();

  /// Identificador persistente del dispositivo donde ocurrió la reproducción.
  TextColumn get deviceId => text()();

  /// Tipo de dispositivo: 'windows', 'android', 'ios' u 'other'.
  /// Permite la comparativa "PC vs. Celular" en el Wrapped.
  TextColumn get deviceType => text()();

  @override
  Set<Column<Object>> get primaryKey => {eventId};
}
