import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../database/app_database.dart';
import 'audio_effects_state.dart';
import 'playback_queue.dart';
import 'player_state.dart';
import 'windows_smtc_bridge.dart';
import 'wrapped_playback_tracker.dart';

/// Claves internas en `AppSettings` para persistir sesión y audio avanzado.
abstract final class AudioSessionSettingKeys {
  static const String lastQueueIds = 'session_last_queue_ids';
  static const String lastQueueIndex = 'session_last_queue_index';
  static const String lastPositionMs = 'session_last_position_ms';
  static const String lastShuffle = 'session_last_shuffle';
  static const String lastRepeat = 'session_last_repeat';
  static const String lastVolume = 'session_last_volume';
  static const String audioEffects = 'audio_effects_config_v1';
  static const String statsEnabled = 'stats_tracking_enabled';
}

/// Motor centralizado de reproducción de Reddy Music (única fuente de verdad).
///
/// Correcciones clave de Fase 1 y Fase 2:
/// - Stream de posición separado (`positionStream`) para cero rebuilds globales a 5 Hz.
/// - Token generacional `_loadGeneration` que evita race conditions y doble reproducción.
/// - Pipeline nativo Android (`AndroidEqualizer` + `AndroidLoudnessEnhancer`).
/// - Crossfade gradual, fade en pausa/reanudación, velocidad, tono, repetición A–B y temporizador.
/// - Gestión completa de `AudioSession` (llamadas, ducking, desconexión de audífonos y Bluetooth).
/// - Persistencia y restauración limpia de la última sesión sin auto-reproducir.
/// - Sincronización con notificación nativa Android, Windows SMTC y widget de inicio Android.
class ReddyAudioHandler extends BaseAudioHandler with SeekHandler {
  ReddyAudioHandler({
    AppDatabase? database,
    WrappedPlaybackTracker? tracker,
    bool enableAudioEngine = true,
  }) : _database = database,
       _tracker = tracker,
       _enableAudioEngine = enableAudioEngine {
    if (_enableAudioEngine) {
      if (!kIsWeb && Platform.isAndroid) {
        _androidEqualizer = AndroidEqualizer();
        _androidLoudnessEnhancer = AndroidLoudnessEnhancer();
        _player = AudioPlayer(
          audioPipeline: AudioPipeline(
            androidAudioEffects: [
              _androidEqualizer!,
              _androidLoudnessEnhancer!,
            ],
          ),
        );
      } else {
        _player = AudioPlayer();
      }
      _bindPlayerStreams(_player!);
    }
  }

  static const MethodChannel _homeWidgetChannel = MethodChannel(
    'com.reddy.music/home_widget',
  );

  final AppDatabase? _database;
  final WrappedPlaybackTracker? _tracker;
  final bool _enableAudioEngine;

  AudioPlayer? _player;
  AndroidEqualizer? _androidEqualizer;
  AndroidLoudnessEnhancer? _androidLoudnessEnhancer;

  final PlaybackQueue _queue = PlaybackQueue();
  final WindowsSmtcBridge _smtc = WindowsSmtcBridge();

  final StreamController<PlayerUiState> _stateController =
      StreamController<PlayerUiState>.broadcast();
  final StreamController<Duration> _positionController =
      StreamController<Duration>.broadcast();

  PlayerUiState _uiState = const PlayerUiState();
  Duration _currentPosition = Duration.zero;

  /// Token monotónico para descartar cargas obsoletas en cambios rápidos de canción.
  int _loadGeneration = 0;
  bool _isCrossfadingOut = false;
  bool _pausedByInterruption = false;
  bool _disposed = false;

  Timer? _sleepCountdownTimer;
  DateTime? _sleepTargetTime;
  DateTime _lastSessionPersistAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastWidgetSyncAt = DateTime.fromMillisecondsSinceEpoch(0);

  final List<StreamSubscription<dynamic>> _subscriptions = [];

  PlayerUiState get uiState => _uiState;
  Duration get currentPosition => _currentPosition;

  /// Stream de baja frecuencia (canción, cola, estado, efectos, temporizador).
  Stream<PlayerUiState> get uiStateStream => _stateController.stream;

  /// Stream de alta frecuencia exclusivo para barras de progreso y letras sincronizadas.
  Stream<Duration> get positionStream => _positionController.stream;

  /// Indica si el ecualizador multibanda por hardware está disponible (Android real).
  bool get isHardwareEqualizerSupported =>
      _enableAudioEngine &&
      !kIsWeb &&
      Platform.isAndroid &&
      _androidEqualizer != null;

  /// Inicializa integraciones de SO (AudioSession, SMTC, Widget Android) y restaura sesión.
  Future<void> initializeSystemIntegrations() async {
    await _loadPersistedAudioSettings();

    if (!_enableAudioEngine || kIsWeb) return;

    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final session = await AudioSession.instance;
        await session.configure(const AudioSessionConfiguration.music());

        // Nunca reanudamos automáticamente tras desconectar auriculares.
        _subscriptions.add(
          session.becomingNoisyEventStream.listen((_) {
            _pausedByInterruption = false;
            unawaited(pause());
          }),
        );

        // Gestión limpia de llamadas y alertas: pausa y reanuda solo si corresponde.
        _subscriptions.add(
          session.interruptionEventStream.listen((event) {
            if (event.begin) {
              if (event.type == AudioInterruptionType.duck) {
                unawaited(
                  _player?.setVolume((_uiState.volume * 0.3).clamp(0.0, 1.0)),
                );
              } else if (_uiState.isPlaying) {
                _pausedByInterruption = true;
                unawaited(_pauseInternal(fade: false));
              }
            } else {
              if (event.type == AudioInterruptionType.duck) {
                unawaited(_player?.setVolume(_uiState.volume));
              } else if (event.type == AudioInterruptionType.pause &&
                  _pausedByInterruption) {
                _pausedByInterruption = false;
                unawaited(play());
              } else {
                _pausedByInterruption = false;
              }
            }
          }),
        );
      } catch (_) {}
    }

    if (Platform.isWindows) {
      await _smtc.initialize(
        onPlay: play,
        onPause: pause,
        onNext: skipToNext,
        onPrevious: skipToPrevious,
        onStop: stop,
      );
    }

    if (Platform.isAndroid) {
      _homeWidgetChannel.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'playPause':
            await togglePlayPause();
          case 'next':
            await skipToNext();
          case 'previous':
            await skipToPrevious();
        }
      });
    }

    await restoreLastSession();
  }

  // --- Acciones principales de reproducción ---

  /// Carga una lista de canciones y reproduce la canción en [initialIndex].
  Future<void> playQueue(List<Track> tracks, {int initialIndex = 0}) async {
    if (tracks.isEmpty) return;
    _pausedByInterruption = false;
    _queue.setQueue(tracks, initialIndex: initialIndex);
    await _loadAndPlayCurrentTrack(autoPlay: true);
    unawaited(_persistSession(force: true));
  }

  /// Inserta una canción justo después de la actual ("Reproducir a continuación").
  Future<void> playNext(Track track) async {
    final becameCurrent = _queue.playNext(track);
    if (becameCurrent) {
      await _loadAndPlayCurrentTrack(autoPlay: true);
    } else {
      _emitUiState();
    }
    unawaited(_persistSession(force: true));
  }

  /// Agrega una canción al final de la cola ("Agregar al final").
  Future<void> addToQueueEnd(Track track) async {
    final becameCurrent = _queue.addToEnd(track);
    if (becameCurrent) {
      await _loadAndPlayCurrentTrack(autoPlay: true);
    } else {
      _emitUiState();
    }
    unawaited(_persistSession(force: true));
  }

  /// Salta a una posición específica de la cola *Up Next* (también usado por scroll).
  Future<void> playAtIndex(int index, {bool autoPlay = true}) async {
    if (!_queue.jumpToIndex(index)) return;
    _pausedByInterruption = false;
    await _loadAndPlayCurrentTrack(autoPlay: autoPlay);
    unawaited(_persistSession(force: true));
  }

  void reorderQueue(int oldIndex, int newIndex) {
    _queue.reorder(oldIndex, newIndex);
    _emitUiState();
    unawaited(_persistSession(force: true));
  }

  Future<void> removeFromQueue(int index) async {
    final removedActive = _queue.removeAt(index);
    if (!removedActive) {
      _emitUiState();
      unawaited(_persistSession(force: true));
      return;
    }

    if (_queue.currentTrack == null) {
      await clearQueue();
    } else {
      await _loadAndPlayCurrentTrack(autoPlay: _uiState.isPlaying);
      unawaited(_persistSession(force: true));
    }
  }

  Future<void> removeMultipleFromQueue(Set<int> indices) async {
    if (indices.isEmpty) return;
    final affectedActive = _queue.removeMultiple(indices);
    if (!affectedActive) {
      _emitUiState();
      unawaited(_persistSession(force: true));
      return;
    }

    if (_queue.currentTrack == null) {
      await clearQueue();
    } else {
      await _loadAndPlayCurrentTrack(autoPlay: _uiState.isPlaying);
      unawaited(_persistSession(force: true));
    }
  }

  bool undoQueueRemoval() {
    final restored = _queue.undoLastRemoval();
    if (restored) {
      _emitUiState();
      unawaited(_persistSession(force: true));
    }
    return restored;
  }

  Future<void> clearQueue() async {
    _loadGeneration++;
    _pausedByInterruption = false;
    await _tracker?.onTrackChanged(null, isPlaying: false);
    _queue.clearAll();
    clearAbLoop();
    cancelSleepTimer();
    await _player?.stop();
    mediaItem.add(null);
    await _smtc.updateTrack(null);
    _updatePosition(Duration.zero);
    _updateAudioServicePlaybackState(playing: false);
    _emitUiState(
      isPlaying: false,
      isBuffering: false,
      duration: Duration.zero,
      clearError: true,
    );
    unawaited(_syncHomeWidget(force: true));
    unawaited(_persistSession(force: true));
  }

  Future<void> togglePlayPause() async {
    if (!_uiState.hasTrack) return;
    if (_uiState.isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  void toggleShuffle() {
    _queue.toggleShuffle();
    _emitUiState();
    unawaited(_persistSession(force: true));
  }

  void cycleRepeatMode() {
    _queue.cycleRepeatMode();
    _emitUiState();
    unawaited(_persistSession(force: true));
  }

  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    await _player?.setVolume(clamped);
    _emitUiState(volume: clamped);
    unawaited(
      _database?.settingsDao.setValue(
        AudioSessionSettingKeys.lastVolume,
        clamped.toStringAsFixed(3),
      ),
    );
  }

  Future<void> seekRelative(Duration delta) async {
    if (!_uiState.hasTrack) return;
    final total = _uiState.effectiveDuration;
    final targetMs = (_currentPosition + delta).inMilliseconds;
    final maxMs = total.inMilliseconds;
    final clampedMs = maxMs > 0
        ? targetMs.clamp(0, maxMs)
        : (targetMs < 0 ? 0 : targetMs);
    await seek(Duration(milliseconds: clampedMs));
  }

  void syncTrack(Track updated) {
    _queue.syncTrackMetadata(updated);
    if (_queue.currentTrack?.id == updated.id) {
      _publishMediaItem(updated);
      _updateAudioServicePlaybackState(playing: _uiState.isPlaying);
    }
    _emitUiState();
  }

  // --- Audio Avanzado (Fase 7 real) ---

  @override
  Future<void> setSpeed(double speed) async {
    final clamped = speed.clamp(0.5, 2.0);
    await _player?.setSpeed(clamped);
    final nextEffects = _uiState.effects.copyWith(speed: clamped);
    _emitUiState(effects: nextEffects);
    _updateAudioServicePlaybackState(playing: _uiState.isPlaying);
    unawaited(_persistAudioEffects(nextEffects));
  }

  Future<void> setPitch(double pitch) async {
    final clamped = pitch.clamp(0.5, 2.0);
    try {
      await _player?.setPitch(clamped);
    } catch (_) {}
    final nextEffects = _uiState.effects.copyWith(pitch: clamped);
    _emitUiState(effects: nextEffects);
    unawaited(_persistAudioEffects(nextEffects));
  }

  Future<void> setCrossfadeSeconds(int seconds) async {
    final clamped = seconds.clamp(0, 12);
    final nextEffects = _uiState.effects.copyWith(crossfadeSeconds: clamped);
    _emitUiState(effects: nextEffects);
    unawaited(_persistAudioEffects(nextEffects));
  }

  Future<void> setFadeOnPauseResume(bool enabled) async {
    final nextEffects = _uiState.effects.copyWith(fadeOnPauseResume: enabled);
    _emitUiState(effects: nextEffects);
    unawaited(_persistAudioEffects(nextEffects));
  }

  Future<void> setGaplessEnabled(bool enabled) async {
    final nextEffects = _uiState.effects.copyWith(gaplessEnabled: enabled);
    _emitUiState(effects: nextEffects);
    unawaited(_persistAudioEffects(nextEffects));
  }

  Future<void> setEqualizerEnabled(bool enabled) async {
    try {
      await _androidEqualizer?.setEnabled(enabled);
    } catch (_) {}
    final nextEffects = _uiState.effects.copyWith(equalizerEnabled: enabled);
    _emitUiState(effects: nextEffects);
    if (enabled) {
      await _applyEqualizerGainsToHardware(nextEffects);
    }
    unawaited(_persistAudioEffects(nextEffects));
  }

  Future<void> selectEqualizerPreset(String presetId) async {
    final preset = EqualizerPreset.byId(presetId);
    final nextEffects = _uiState.effects.copyWith(
      presetId: preset.id,
      customBandGainsDb: preset.id == 'custom'
          ? _uiState.effects.customBandGainsDb
          : List<double>.of(preset.gainsDb),
      equalizerEnabled: true,
    );
    _emitUiState(effects: nextEffects);
    try {
      await _androidEqualizer?.setEnabled(true);
    } catch (_) {}
    await _applyEqualizerGainsToHardware(nextEffects);
    unawaited(_persistAudioEffects(nextEffects));
  }

  Future<void> setEqualizerBandGain(int bandIndex, double gainDb) async {
    final updated = List<double>.of(_uiState.effects.customBandGainsDb);
    while (updated.length <= bandIndex) {
      updated.add(0.0);
    }
    updated[bandIndex] = gainDb.clamp(-12.0, 12.0);
    final nextEffects = _uiState.effects.copyWith(
      presetId: 'custom',
      customBandGainsDb: updated,
      equalizerEnabled: true,
    );
    _emitUiState(effects: nextEffects);

    try {
      await _androidEqualizer?.setEnabled(true);
      final params = await _androidEqualizer?.parameters;
      if (params != null && bandIndex < params.bands.length) {
        final clamped = gainDb.clamp(params.minDecibels, params.maxDecibels);
        await params.bands[bandIndex].setGain(clamped);
      }
    } catch (_) {}

    unawaited(_persistAudioEffects(nextEffects));
  }

  Future<List<HardwareEqBand>> getHardwareEqualizerBands() async {
    if (!isHardwareEqualizerSupported) return const [];
    try {
      final params = await _androidEqualizer!.parameters;
      return [
        for (var i = 0; i < params.bands.length; i++)
          HardwareEqBand(
            index: i,
            centerFrequencyHz: params.bands[i].centerFrequency,
            gainDb: params.bands[i].gain,
            minDb: params.minDecibels,
            maxDb: params.maxDecibels,
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> setLoudnessBoost({bool? enabled, double? gainDb}) async {
    final nextEnabled = enabled ?? _uiState.effects.loudnessBoostEnabled;
    final nextGain = (gainDb ?? _uiState.effects.loudnessGainDb).clamp(
      0.0,
      12.0,
    );
    try {
      await _androidLoudnessEnhancer?.setEnabled(nextEnabled);
      await _androidLoudnessEnhancer?.setTargetGain(nextGain / 10.0);
    } catch (_) {}
    final nextEffects = _uiState.effects.copyWith(
      loudnessBoostEnabled: nextEnabled,
      loudnessGainDb: nextGain,
    );
    _emitUiState(effects: nextEffects);
    unawaited(_persistAudioEffects(nextEffects));
  }

  // --- Repetición A–B real ---

  void setAbLoopPointA([Duration? point]) {
    final p = point ?? _currentPosition;
    _emitUiState(abLoopStart: p, clearAbLoopEnd: true);
  }

  void setAbLoopPointB([Duration? point]) {
    final start = _uiState.abLoopStart;
    if (start == null) {
      setAbLoopPointA(point);
      return;
    }
    final end = point ?? _currentPosition;
    if (end <= start + const Duration(milliseconds: 500)) return;
    _emitUiState(abLoopEnd: end);
  }

  void clearAbLoop() {
    if (_uiState.abLoopStart == null && _uiState.abLoopEnd == null) return;
    _emitUiState(clearAbLoopStart: true, clearAbLoopEnd: true);
  }

  // --- Temporizador de apagado real ---

  void setSleepTimerDuration(Duration duration) {
    _sleepCountdownTimer?.cancel();
    if (duration <= Duration.zero) {
      cancelSleepTimer();
      return;
    }
    _sleepTargetTime = DateTime.now().add(duration);
    _emitUiState(
      sleepTimerMode: SleepTimerMode.duration,
      sleepTimerRemaining: duration,
    );
    _sleepCountdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      final target = _sleepTargetTime;
      if (target == null) {
        cancelSleepTimer();
        return;
      }
      final remaining = target.difference(DateTime.now());
      if (remaining <= Duration.zero) {
        cancelSleepTimer();
        unawaited(pause());
      } else {
        _emitUiState(sleepTimerRemaining: remaining);
      }
    });
  }

  void setSleepTimerMode(SleepTimerMode mode) {
    _sleepCountdownTimer?.cancel();
    _sleepTargetTime = null;
    if (mode == SleepTimerMode.off) {
      cancelSleepTimer();
      return;
    }
    _emitUiState(sleepTimerMode: mode, clearSleepTimerRemaining: true);
  }

  void cancelSleepTimer() {
    _sleepCountdownTimer?.cancel();
    _sleepCountdownTimer = null;
    _sleepTargetTime = null;
    if (_uiState.sleepTimerMode != SleepTimerMode.off ||
        _uiState.sleepTimerRemaining != null) {
      _emitUiState(
        sleepTimerMode: SleepTimerMode.off,
        clearSleepTimerRemaining: true,
      );
    }
  }

  Future<void> setStatsTrackingEnabled(bool enabled) async {
    _tracker?.trackingEnabled = enabled;
    await _database?.settingsDao.setValue(
      AudioSessionSettingKeys.statsEnabled,
      enabled ? 'true' : 'false',
    );
  }

  // --- Overrides de BaseAudioHandler (Notificación, Pantalla de Bloqueo y Bluetooth) ---

  @override
  Future<void> play() async {
    if (!_uiState.hasTrack) return;
    _pausedByInterruption = false;

    if (_enableAudioEngine && _player != null) {
      if (_player!.audioSource == null) {
        await _loadAndPlayCurrentTrack(
          autoPlay: true,
          initialPosition: _currentPosition,
        );
        return;
      }
      if (_uiState.effects.fadeOnPauseResume) {
        await _player!.setVolume(0.05);
        unawaited(_player!.play());
        await _rampVolume(from: 0.05, to: _uiState.volume, steps: 6);
      } else {
        await _player!.setVolume(_uiState.volume);
        await _player!.play();
      }
    } else {
      _tracker?.onPlayingStateChanged(true);
      _emitUiState(isPlaying: true);
    }
  }

  @override
  Future<void> pause() async {
    _pausedByInterruption = false;
    await _pauseInternal(fade: _uiState.effects.fadeOnPauseResume);
    unawaited(_persistSession(force: true));
  }

  Future<void> _pauseInternal({required bool fade}) async {
    if (_enableAudioEngine && _player != null) {
      if (fade && _uiState.isPlaying) {
        await _rampVolume(from: _uiState.volume, to: 0.05, steps: 5);
      }
      await _player!.pause();
      await _player!.setVolume(_uiState.volume);
    } else {
      _tracker?.onPlayingStateChanged(false);
      _emitUiState(isPlaying: false);
    }
  }

  @override
  Future<void> seek(Duration position) async {
    if (!_uiState.hasTrack) return;
    if (_enableAudioEngine) {
      await _player?.seek(position);
    }
    _updatePosition(position);
    _updateAudioServicePlaybackState(playing: _uiState.isPlaying);
    unawaited(_persistSession(force: false));
  }

  @override
  Future<void> skipToNext() async {
    _pausedByInterruption = false;
    if (!_queue.moveNext(autoAdvance: false)) {
      await pause();
      return;
    }
    await _loadAndPlayCurrentTrack(autoPlay: true);
    unawaited(_persistSession(force: true));
  }

  @override
  Future<void> skipToPrevious() async {
    _pausedByInterruption = false;
    if (_currentPosition > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }

    if (!_queue.movePrevious()) {
      await seek(Duration.zero);
      return;
    }
    await _loadAndPlayCurrentTrack(autoPlay: true);
    unawaited(_persistSession(force: true));
  }

  @override
  Future<void> stop() async {
    _loadGeneration++;
    _pausedByInterruption = false;
    await _tracker?.flushCurrentSession();
    await _player?.stop();
    await _smtc.updatePlaybackStatus(
      hasTrack: _uiState.hasTrack,
      isPlaying: false,
    );
    _updatePosition(Duration.zero);
    _updateAudioServicePlaybackState(playing: false);
    _emitUiState(isPlaying: false, isBuffering: false);
    unawaited(_syncHomeWidget(force: true));
    unawaited(_persistSession(force: true));
    await super.stop();
  }

  @override
  Future<dynamic> customAction(
    String name, [
    Map<String, dynamic>? extras,
  ]) async {
    if (name == 'toggleFavorite') {
      final current = _queue.currentTrack;
      final db = _database;
      if (current != null && db != null) {
        final nextFav = !current.isFavorite;
        await db.tracksDao.setFavorite(current.id, isFavorite: nextFav);
        syncTrack(current.copyWith(isFavorite: nextFav));
      }
    }
    return null;
  }

  Future<void> disposeResources() async {
    if (_disposed) return;
    _disposed = true;
    _sleepCountdownTimer?.cancel();
    await _persistSession(force: true);
    await _tracker?.flushCurrentSession();
    for (final sub in _subscriptions) {
      await sub.cancel();
    }
    _subscriptions.clear();
    await _smtc.dispose();
    await _player?.dispose();
    await _positionController.close();
    await _stateController.close();
  }

  // --- Restauración de última sesión (sin auto-reproducir) ---

  Future<void> restoreLastSession() async {
    final db = _database;
    if (db == null || _uiState.hasTrack) return;

    try {
      final idsJson = await db.settingsDao.getValue(
        AudioSessionSettingKeys.lastQueueIds,
      );
      if (idsJson == null || idsJson.isEmpty) return;

      final decodedIds = (jsonDecode(idsJson) as List<dynamic>).cast<String>();
      if (decodedIds.isEmpty) return;

      final allTracks = await db.tracksDao.getAllTracks();
      final byId = {for (final t in allTracks) t.id: t};
      final restoredTracks = <Track>[
        for (final id in decodedIds)
          if (byId[id] != null && !byId[id]!.isMissing) byId[id]!,
      ];
      if (restoredTracks.isEmpty) return;

      final savedIndex =
          int.tryParse(
            await db.settingsDao.getValue(
                  AudioSessionSettingKeys.lastQueueIndex,
                ) ??
                '0',
          ) ??
          0;
      final savedPosMs =
          int.tryParse(
            await db.settingsDao.getValue(
                  AudioSessionSettingKeys.lastPositionMs,
                ) ??
                '0',
          ) ??
          0;
      final savedShuffle =
          (await db.settingsDao.getValue(
            AudioSessionSettingKeys.lastShuffle,
          )) ==
          'true';
      final savedRepeat = RepeatModeSetting.fromStorage(
        await db.settingsDao.getValue(AudioSessionSettingKeys.lastRepeat),
      );

      _queue.restoreSnapshot(
        tracks: restoredTracks,
        currentIndex: savedIndex,
        shuffleEnabled: savedShuffle,
        repeatMode: savedRepeat,
      );

      final track = _queue.currentTrack;
      if (track == null) return;

      final restoredPos = Duration(
        milliseconds: savedPosMs.clamp(
          0,
          track.durationMs > 0 ? track.durationMs : savedPosMs,
        ),
      );
      _updatePosition(restoredPos);
      _publishMediaItem(track);
      await _smtc.updateTrack(track);
      _emitUiState(
        isPlaying: false,
        isBuffering: false,
        duration: Duration(milliseconds: track.durationMs),
      );
      unawaited(_syncHomeWidget(force: true));
    } catch (_) {
      // Si la sesión guardada está corrupta, arrancamos limpios sin crashear.
    }
  }

  // --- Lógica interna ---

  Future<void> _loadAndPlayCurrentTrack({
    required bool autoPlay,
    Duration initialPosition = Duration.zero,
    bool fadeIn = false,
  }) async {
    final myGen = ++_loadGeneration;
    _isCrossfadingOut = false;
    clearAbLoop();

    final track = _queue.currentTrack;
    if (track == null) {
      await clearQueue();
      return;
    }

    try {
      await _tracker?.onTrackChanged(track, isPlaying: false);
      if (myGen != _loadGeneration || _disposed) return;

      final filePath = track.filePath;
      if (_enableAudioEngine &&
          (filePath == null ||
              filePath.isEmpty ||
              !File(filePath).existsSync())) {
        _updatePosition(Duration.zero);
        _emitUiState(
          isPlaying: false,
          isBuffering: false,
          duration: Duration(milliseconds: track.durationMs),
          errorMessage: 'Archivo no encontrado: ${track.title}',
        );
        return;
      }

      _publishMediaItem(track);
      await _smtc.updateTrack(track);
      _updatePosition(initialPosition);

      _emitUiState(
        isBuffering: _enableAudioEngine,
        duration: Duration(milliseconds: track.durationMs),
        clearError: true,
      );
      unawaited(_syncHomeWidget(force: true));

      if (_enableAudioEngine && _player != null) {
        // Detenemos cualquier reproducción en curso antes de cargar la nueva fuente.
        await _player!.stop();
        if (myGen != _loadGeneration || _disposed) return;

        final loadedDuration = await _player!.setAudioSource(
          AudioSource.file(filePath!),
          initialPosition: initialPosition,
        );
        if (myGen != _loadGeneration || _disposed) return;

        await _player!.setSpeed(_uiState.effects.speed);
        try {
          await _player!.setPitch(_uiState.effects.pitch);
        } catch (_) {}

        final startVolume = fadeIn ? 0.05 : _uiState.volume;
        await _player!.setVolume(startVolume);

        _emitUiState(
          duration: loadedDuration ?? Duration(milliseconds: track.durationMs),
          isBuffering: false,
        );

        if (autoPlay) {
          unawaited(_player!.play());
          if (fadeIn) {
            await _rampVolume(
              from: 0.05,
              to: _uiState.volume,
              steps: 10,
              stepDelayMs: 60,
              generationGuard: myGen,
            );
          }
        }
      } else {
        _tracker?.onPlayingStateChanged(autoPlay);
        _emitUiState(isPlaying: autoPlay, isBuffering: false);
      }
    } catch (error) {
      if (myGen != _loadGeneration || _disposed) return;
      _emitUiState(
        isPlaying: false,
        isBuffering: false,
        errorMessage: 'No se pudo reproducir “${track.title}”: $error',
      );
    }
  }

  void _bindPlayerStreams(AudioPlayer player) {
    _subscriptions.add(
      player.playerStateStream.listen((state) {
        final isBuffering =
            state.processingState == ProcessingState.loading ||
            state.processingState == ProcessingState.buffering;

        _tracker?.onPlayingStateChanged(state.playing && !isBuffering);

        _emitUiState(isPlaying: state.playing, isBuffering: isBuffering);
        _updateAudioServicePlaybackState(
          playing: state.playing,
          processingState: state.processingState,
        );
        unawaited(
          _smtc.updatePlaybackStatus(
            hasTrack: _uiState.hasTrack,
            isPlaying: state.playing,
          ),
        );
        unawaited(_syncHomeWidget(force: false));

        if (state.processingState == ProcessingState.completed) {
          unawaited(_handleTrackCompleted());
        }
      }),
    );

    _subscriptions.add(
      player.positionStream.listen((position) {
        _updatePosition(position);

        // Repetición A-B real.
        if (_uiState.isAbLoopActive &&
            _uiState.isPlaying &&
            position >= _uiState.abLoopEnd!) {
          unawaited(seek(_uiState.abLoopStart!));
          return;
        }

        // Crossfade real configurable (0..12 s).
        final cfSec = _uiState.effects.crossfadeSeconds;
        final total = _uiState.effectiveDuration;
        if (cfSec > 0 &&
            _uiState.isPlaying &&
            !_isCrossfadingOut &&
            total > Duration(seconds: cfSec + 2) &&
            _queue.repeatMode != RepeatModeSetting.one &&
            _uiState.hasNext) {
          final remaining = total - position;
          if (remaining <= Duration(seconds: cfSec) &&
              remaining > const Duration(milliseconds: 250)) {
            _isCrossfadingOut = true;
            unawaited(_performCrossfadeTransition(cfSec));
          }
        }
      }),
    );

    _subscriptions.add(
      player.durationStream.listen((duration) {
        if (duration != null && duration > Duration.zero) {
          _emitUiState(duration: duration);
          final current = _queue.currentTrack;
          if (current != null) {
            _publishMediaItem(current, overrideDuration: duration);
          }
        }
      }),
    );
  }

  Future<void> _performCrossfadeTransition(int crossfadeSeconds) async {
    final myGen = _loadGeneration;
    final fadeDurationMs = (crossfadeSeconds * 500).clamp(400, 4000);
    const steps = 10;
    await _rampVolume(
      from: _uiState.volume,
      to: 0.05,
      steps: steps,
      stepDelayMs: fadeDurationMs ~/ steps,
      generationGuard: myGen,
    );
    if (myGen != _loadGeneration || _disposed || !_uiState.isPlaying) {
      _isCrossfadingOut = false;
      return;
    }

    await _tracker?.flushCurrentSession();
    if (_queue.moveNext(autoAdvance: true)) {
      await _loadAndPlayCurrentTrack(autoPlay: true, fadeIn: true);
    }
  }

  Future<void> _handleTrackCompleted() async {
    await _tracker?.flushCurrentSession();

    // Temporizador: detener al terminar la canción actual.
    if (_uiState.sleepTimerMode == SleepTimerMode.endOfTrack) {
      cancelSleepTimer();
      await _player?.pause();
      await _player?.seek(Duration.zero);
      _updatePosition(Duration.zero);
      _emitUiState(isPlaying: false);
      return;
    }

    if (_queue.repeatMode == RepeatModeSetting.one) {
      final current = _queue.currentTrack;
      await _tracker?.onTrackChanged(current, isPlaying: true);
      await _player?.seek(Duration.zero);
      await _player?.play();
      return;
    }

    // Temporizador: detener al terminar la cola actual.
    final isLastInQueue = _queue.currentIndex + 1 >= _queue.queue.length;
    if (_uiState.sleepTimerMode == SleepTimerMode.endOfPlaylist &&
        isLastInQueue) {
      cancelSleepTimer();
      await _player?.pause();
      await _player?.seek(Duration.zero);
      _updatePosition(Duration.zero);
      _emitUiState(isPlaying: false);
      return;
    }

    if (_queue.moveNext(autoAdvance: true)) {
      await _loadAndPlayCurrentTrack(autoPlay: true);
      unawaited(_persistSession(force: true));
    } else {
      await _player?.pause();
      await _player?.seek(Duration.zero);
      _updatePosition(Duration.zero);
      _emitUiState(isPlaying: false);
    }
  }

  Future<void> _rampVolume({
    required double from,
    required double to,
    int steps = 6,
    int stepDelayMs = 22,
    int? generationGuard,
  }) async {
    final player = _player;
    if (player == null) return;
    for (var i = 1; i <= steps; i++) {
      if (_disposed) return;
      if (generationGuard != null && generationGuard != _loadGeneration) return;
      final t = i / steps;
      final vol = (from + (to - from) * t).clamp(0.0, 1.0);
      await player.setVolume(vol);
      await Future<void>.delayed(Duration(milliseconds: stepDelayMs));
    }
  }

  void _publishMediaItem(Track track, {Duration? overrideDuration}) {
    final coverPath = track.coverPath;
    final artUri =
        coverPath != null &&
            coverPath.isNotEmpty &&
            File(coverPath).existsSync()
        ? Uri.file(coverPath)
        : null;

    mediaItem.add(
      MediaItem(
        id: track.id,
        title: track.title,
        artist: track.artist,
        album: track.album,
        duration:
            overrideDuration ??
            (track.durationMs > 0
                ? Duration(milliseconds: track.durationMs)
                : null),
        artUri: artUri,
        extras: {'isFavorite': track.isFavorite},
      ),
    );
  }

  void _updateAudioServicePlaybackState({
    required bool playing,
    ProcessingState? processingState,
  }) {
    final mappedProcessingState = switch (processingState) {
      ProcessingState.loading => AudioProcessingState.loading,
      ProcessingState.buffering => AudioProcessingState.buffering,
      ProcessingState.ready => AudioProcessingState.ready,
      ProcessingState.completed => AudioProcessingState.completed,
      _ =>
        _uiState.hasTrack
            ? AudioProcessingState.ready
            : AudioProcessingState.idle,
    };

    final isFavorite = _queue.currentTrack?.isFavorite ?? false;

    playbackState.add(
      PlaybackState(
        controls: [
          MediaControl.skipToPrevious,
          if (playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.custom(
            androidIcon: isFavorite
                ? 'drawable/ic_favorite_filled'
                : 'drawable/ic_favorite_border',
            label: isFavorite ? 'Quitar favorito' : 'Favorito',
            name: 'toggleFavorite',
          ),
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
          MediaAction.stop,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: mappedProcessingState,
        playing: playing,
        updatePosition: _currentPosition,
        speed: _uiState.effects.speed,
        queueIndex: _queue.currentIndex >= 0 ? _queue.currentIndex : null,
      ),
    );
  }

  void _updatePosition(Duration pos) {
    _currentPosition = pos;
    if (!_positionController.isClosed) {
      _positionController.add(pos);
    }
  }

  void _emitUiState({
    bool? isPlaying,
    bool? isBuffering,
    Duration? duration,
    double? volume,
    AudioEffectsConfig? effects,
    Duration? abLoopStart,
    bool clearAbLoopStart = false,
    Duration? abLoopEnd,
    bool clearAbLoopEnd = false,
    SleepTimerMode? sleepTimerMode,
    Duration? sleepTimerRemaining,
    bool clearSleepTimerRemaining = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    if (_disposed) return;

    _uiState = _uiState.copyWith(
      queue: _queue.queue,
      currentIndex: _queue.currentIndex,
      shuffleEnabled: _queue.shuffleEnabled,
      repeatMode: _queue.repeatMode,
      canUndoQueueRemoval: _queue.canUndoRemoval,
      isPlaying: isPlaying,
      isBuffering: isBuffering,
      position: _currentPosition,
      duration: duration,
      volume: volume,
      effects: effects,
      abLoopStart: abLoopStart,
      clearAbLoopStart: clearAbLoopStart,
      abLoopEnd: abLoopEnd,
      clearAbLoopEnd: clearAbLoopEnd,
      sleepTimerMode: sleepTimerMode,
      sleepTimerRemaining: sleepTimerRemaining,
      clearSleepTimerRemaining: clearSleepTimerRemaining,
      errorMessage: errorMessage,
      clearError: clearError,
    );

    if (!_stateController.isClosed) {
      _stateController.add(_uiState);
    }
  }

  Future<void> _loadPersistedAudioSettings() async {
    final db = _database;
    if (db == null) return;
    try {
      final volRaw = await db.settingsDao.getValue(
        AudioSessionSettingKeys.lastVolume,
      );
      final volume = (double.tryParse(volRaw ?? '') ?? 1.0).clamp(0.0, 1.0);

      final effectsRaw = await db.settingsDao.getValue(
        AudioSessionSettingKeys.audioEffects,
      );
      final effects = AudioEffectsConfig.fromJsonString(effectsRaw);

      final statsRaw = await db.settingsDao.getValue(
        AudioSessionSettingKeys.statsEnabled,
      );
      if (statsRaw != null) {
        _tracker?.trackingEnabled = statsRaw != 'false';
      }

      _emitUiState(volume: volume, effects: effects);

      if (_enableAudioEngine) {
        await _player?.setVolume(volume);
        if (isHardwareEqualizerSupported) {
          await _androidEqualizer?.setEnabled(effects.equalizerEnabled);
          if (effects.equalizerEnabled) {
            await _applyEqualizerGainsToHardware(effects);
          }
          await _androidLoudnessEnhancer?.setEnabled(
            effects.loudnessBoostEnabled,
          );
          await _androidLoudnessEnhancer?.setTargetGain(
            effects.loudnessGainDb / 10.0,
          );
        }
      }
    } catch (_) {}
  }

  Future<void> _applyEqualizerGainsToHardware(AudioEffectsConfig config) async {
    if (!isHardwareEqualizerSupported) return;
    try {
      final params = await _androidEqualizer!.parameters;
      final gains = config.presetId == 'custom'
          ? config.customBandGainsDb
          : EqualizerPreset.byId(config.presetId).gainsDb;
      for (var i = 0; i < params.bands.length; i++) {
        final rawGain = i < gains.length ? gains[i] : 0.0;
        final clamped = rawGain.clamp(params.minDecibels, params.maxDecibels);
        await params.bands[i].setGain(clamped);
      }
    } catch (_) {}
  }

  Future<void> _persistAudioEffects(AudioEffectsConfig config) async {
    await _database?.settingsDao.setValue(
      AudioSessionSettingKeys.audioEffects,
      config.toJsonString(),
    );
  }

  Future<void> _persistSession({required bool force}) async {
    final db = _database;
    if (db == null) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastSessionPersistAt).inSeconds < 5) {
      return;
    }
    _lastSessionPersistAt = now;

    try {
      final ids = _queue.queue.map((t) => t.id).toList();
      await db.settingsDao.setValue(
        AudioSessionSettingKeys.lastQueueIds,
        jsonEncode(ids),
      );
      await db.settingsDao.setValue(
        AudioSessionSettingKeys.lastQueueIndex,
        '${_queue.currentIndex}',
      );
      await db.settingsDao.setValue(
        AudioSessionSettingKeys.lastPositionMs,
        '${_currentPosition.inMilliseconds}',
      );
      await db.settingsDao.setValue(
        AudioSessionSettingKeys.lastShuffle,
        _queue.shuffleEnabled ? 'true' : 'false',
      );
      await db.settingsDao.setValue(
        AudioSessionSettingKeys.lastRepeat,
        _queue.repeatMode.name,
      );
    } catch (_) {}
  }

  Future<void> _syncHomeWidget({required bool force}) async {
    if (kIsWeb || !Platform.isAndroid || !_enableAudioEngine) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastWidgetSyncAt).inMilliseconds < 400) {
      return;
    }
    _lastWidgetSyncAt = now;

    try {
      final track = _queue.currentTrack;
      await _homeWidgetChannel.invokeMethod<void>('updateWidget', {
        'title': track?.title ?? 'Reddy Music',
        'artist': track?.artist ?? 'Toca para abrir',
        'isPlaying': _uiState.isPlaying,
        'hasTrack': track != null,
      });
    } catch (_) {}
  }
}
