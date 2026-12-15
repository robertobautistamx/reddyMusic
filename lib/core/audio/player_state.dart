import '../database/app_database.dart';
import 'audio_effects_state.dart';

/// Modos de repetición soportados por el reproductor de Reddy Music.
enum RepeatModeSetting {
  off('Sin repetir'),
  all('Repetir todo'),
  one('Repetir una');

  const RepeatModeSetting(this.label);

  final String label;

  RepeatModeSetting get next => switch (this) {
    RepeatModeSetting.off => RepeatModeSetting.all,
    RepeatModeSetting.all => RepeatModeSetting.one,
    RepeatModeSetting.one => RepeatModeSetting.off,
  };

  static RepeatModeSetting fromStorage(String? value) {
    return switch (value) {
      'all' => RepeatModeSetting.all,
      'one' => RepeatModeSetting.one,
      _ => RepeatModeSetting.off,
    };
  }
}

/// Estado inmutable de baja frecuencia del reproductor observado por la interfaz.
///
/// NOTA DE RENDIMIENTO (Fase 1):
/// La posición actual (`Duration`) se entrega por un stream independiente
/// (`playerPositionProvider`) para evitar reconstruir pantallas enteras 5 veces
/// por segundo mientras suena una canción.
class PlayerUiState {
  const PlayerUiState({
    this.queue = const [],
    this.currentIndex = -1,
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.shuffleEnabled = false,
    this.repeatMode = RepeatModeSetting.off,
    this.volume = 1.0,
    this.canUndoQueueRemoval = false,
    this.effects = const AudioEffectsConfig(),
    this.abLoopStart,
    this.abLoopEnd,
    this.sleepTimerMode = SleepTimerMode.off,
    this.sleepTimerRemaining,
    this.errorMessage,
  });

  final List<Track> queue;
  final int currentIndex;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final bool shuffleEnabled;
  final RepeatModeSetting repeatMode;
  final double volume;
  final bool canUndoQueueRemoval;
  final AudioEffectsConfig effects;
  final Duration? abLoopStart;
  final Duration? abLoopEnd;
  final SleepTimerMode sleepTimerMode;
  final Duration? sleepTimerRemaining;
  final String? errorMessage;

  Track? get currentTrack {
    if (currentIndex < 0 || currentIndex >= queue.length) return null;
    return queue[currentIndex];
  }

  bool get hasTrack => currentTrack != null;

  bool get hasNext {
    if (queue.isEmpty || currentIndex < 0) return false;
    if (repeatMode == RepeatModeSetting.all) return true;
    return currentIndex + 1 < queue.length;
  }

  bool get hasPrevious {
    if (queue.isEmpty || currentIndex < 0) return false;
    if (repeatMode == RepeatModeSetting.all) return true;
    return currentIndex > 0;
  }

  bool get isAbLoopActive =>
      abLoopStart != null && abLoopEnd != null && abLoopEnd! > abLoopStart!;

  bool get isSleepTimerActive => sleepTimerMode != SleepTimerMode.off;

  double get progressFraction {
    final totalMs = effectiveDuration.inMilliseconds;
    if (totalMs <= 0) return 0.0;
    return (position.inMilliseconds / totalMs).clamp(0.0, 1.0);
  }

  Duration get effectiveDuration {
    if (duration > Duration.zero) return duration;
    final trackMs = currentTrack?.durationMs ?? 0;
    return trackMs > 0 ? Duration(milliseconds: trackMs) : Duration.zero;
  }

  PlayerUiState copyWith({
    List<Track>? queue,
    int? currentIndex,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
    bool? shuffleEnabled,
    RepeatModeSetting? repeatMode,
    double? volume,
    bool? canUndoQueueRemoval,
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
    return PlayerUiState(
      queue: queue ?? this.queue,
      currentIndex: currentIndex ?? this.currentIndex,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      shuffleEnabled: shuffleEnabled ?? this.shuffleEnabled,
      repeatMode: repeatMode ?? this.repeatMode,
      volume: volume ?? this.volume,
      canUndoQueueRemoval: canUndoQueueRemoval ?? this.canUndoQueueRemoval,
      effects: effects ?? this.effects,
      abLoopStart: clearAbLoopStart ? null : (abLoopStart ?? this.abLoopStart),
      abLoopEnd: clearAbLoopEnd ? null : (abLoopEnd ?? this.abLoopEnd),
      sleepTimerMode: sleepTimerMode ?? this.sleepTimerMode,
      sleepTimerRemaining: clearSleepTimerRemaining
          ? null
          : (sleepTimerRemaining ?? this.sleepTimerRemaining),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}
