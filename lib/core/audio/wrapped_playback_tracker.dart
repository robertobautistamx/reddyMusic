import 'package:uuid/uuid.dart';

import '../database/app_database.dart';
import '../database/daos/playback_events_dao.dart';
import '../database/daos/settings_dao.dart';
import '../platform/device_platform.dart';

/// Registra sesiones reales de escucha en SQLite para alimentar el módulo Wrapped.
///
/// Acumula únicamente el tiempo efectivo mientras la música está reproduciéndose
/// (pausar la canción no infla los minutos escuchados). Cuando la pista termina,
/// cambia o se detiene, guarda un evento único con UUID si superó el umbral mínimo.
class WrappedPlaybackTracker {
  WrappedPlaybackTracker({
    required PlaybackEventsDao playbackEventsDao,
    required SettingsDao settingsDao,
    DateTime Function()? clock,
    String? deviceTypeOverride,
  }) : _playbackEventsDao = playbackEventsDao,
       _settingsDao = settingsDao,
       _clock = clock ?? DateTime.now,
       _deviceType = deviceTypeOverride ?? DevicePlatform.deviceTypeKey;

  final PlaybackEventsDao _playbackEventsDao;
  final SettingsDao _settingsDao;
  final DateTime Function() _clock;
  final String _deviceType;

  static const _uuid = Uuid();

  /// Umbral estándar: 30 segundos o el 50 % de pistas cortas (mínimo 5 s).
  static const int _standardThresholdMs = 30000;
  static const int _minShortTrackThresholdMs = 5000;

  /// Permite activar o desactivar el registro de estadísticas locales desde Ajustes.
  bool trackingEnabled = true;

  Track? _activeTrack;
  DateTime? _playingSince;
  int _accumulatedMs = 0;
  String? _cachedDeviceId;

  /// Notifica que cambió la pista activa (cierra y guarda la sesión anterior).
  Future<void> onTrackChanged(
    Track? nextTrack, {
    required bool isPlaying,
  }) async {
    await flushCurrentSession();
    _activeTrack = nextTrack;
    _accumulatedMs = 0;
    _playingSince = (nextTrack != null && isPlaying) ? _clock() : null;
  }

  /// Notifica cambios entre reproducción y pausa para la pista actual.
  void onPlayingStateChanged(bool isPlaying) {
    if (_activeTrack == null) return;

    if (isPlaying) {
      _playingSince ??= _clock();
    } else {
      _pauseAccumulation();
    }
  }

  /// Cierra la sesión activa y, si cumple el umbral mínimo, la guarda en SQLite.
  Future<bool> flushCurrentSession() async {
    _pauseAccumulation();

    final track = _activeTrack;
    final playedMs = _accumulatedMs;
    _accumulatedMs = 0;

    if (!trackingEnabled || track == null || playedMs <= 0) {
      return false;
    }

    final thresholdMs = _computeThresholdMs(track.durationMs);
    if (playedMs < thresholdMs) {
      return false;
    }

    final deviceId =
        _cachedDeviceId ?? await _settingsDao.getOrCreateDeviceId();
    _cachedDeviceId = deviceId;

    final clampedMs = track.durationMs > 0
        ? playedMs.clamp(0, track.durationMs)
        : playedMs;
    final completed = track.durationMs > 0
        ? clampedMs >= (track.durationMs * 0.8).round()
        : clampedMs >= _standardThresholdMs;

    await _playbackEventsDao.recordPlaybackEvent(
      eventId: _uuid.v4(),
      trackId: track.id,
      playedAt: _clock(),
      durationPlayedMs: clampedMs,
      completed: completed,
      deviceId: deviceId,
      deviceType: _deviceType,
    );

    return true;
  }

  void _pauseAccumulation() {
    final startedAt = _playingSince;
    if (startedAt == null) return;

    final elapsedMs = _clock().difference(startedAt).inMilliseconds;
    if (elapsedMs > 0) {
      _accumulatedMs += elapsedMs;
    }
    _playingSince = null;
  }

  int _computeThresholdMs(int trackDurationMs) {
    if (trackDurationMs <= 0) return _standardThresholdMs;
    final halfTrack = (trackDurationMs * 0.5).round();
    if (halfTrack < _standardThresholdMs) {
      return halfTrack < _minShortTrackThresholdMs
          ? _minShortTrackThresholdMs
          : halfTrack;
    }
    return _standardThresholdMs;
  }
}
