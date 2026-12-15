import 'dart:convert';

/// Modos disponibles para el temporizador de apagado.
enum SleepTimerMode {
  off('Desactivado'),
  duration('Por tiempo'),
  endOfTrack('Al terminar la canción'),
  endOfPlaylist('Al terminar la cola');

  const SleepTimerMode(this.label);
  final String label;
}

/// Presets reales para el ecualizador de 5 bandas (en dB, de -10 a +10).
class EqualizerPreset {
  const EqualizerPreset({
    required this.id,
    required this.name,
    required this.gainsDb,
  });

  final String id;
  final String name;

  /// Ganancias relativas por banda (60 Hz, 230 Hz, 910 Hz, 3.6 kHz, 14 kHz).
  final List<double> gainsDb;

  static const List<EqualizerPreset> defaults = [
    EqualizerPreset(id: 'normal', name: 'Normal', gainsDb: [0, 0, 0, 0, 0]),
    EqualizerPreset(id: 'rock', name: 'Rock', gainsDb: [4, 2, -1, 3, 4]),
    EqualizerPreset(id: 'pop', name: 'Pop', gainsDb: [-1, 2, 4, 2, -1]),
    EqualizerPreset(
      id: 'electronic',
      name: 'Electrónica',
      gainsDb: [5, 3, 0, 2, 4],
    ),
    EqualizerPreset(
      id: 'reggaeton',
      name: 'Reguetón',
      gainsDb: [6, 4, 0, 2, 2],
    ),
    EqualizerPreset(id: 'jazz', name: 'Jazz', gainsDb: [2, 1, 2, 3, 2]),
    EqualizerPreset(id: 'classical', name: 'Clásica', gainsDb: [3, 2, 0, 2, 4]),
    EqualizerPreset(id: 'hiphop', name: 'Hip Hop', gainsDb: [5, 3, -1, 1, 2]),
    EqualizerPreset(id: 'acoustic', name: 'Acústica', gainsDb: [2, 1, 2, 3, 1]),
    EqualizerPreset(id: 'bass', name: 'Graves', gainsDb: [7, 4, 0, -1, -1]),
    EqualizerPreset(id: 'vocals', name: 'Voces', gainsDb: [-2, 1, 5, 3, 0]),
    EqualizerPreset(
      id: 'custom',
      name: 'Personalizado',
      gainsDb: [0, 0, 0, 0, 0],
    ),
  ];

  static EqualizerPreset byId(String id) {
    return defaults.firstWhere((p) => p.id == id, orElse: () => defaults.first);
  }
}

/// Información real de una banda de hardware expuesta por `AndroidEqualizer`.
class HardwareEqBand {
  const HardwareEqBand({
    required this.index,
    required this.centerFrequencyHz,
    required this.gainDb,
    required this.minDb,
    required this.maxDb,
  });

  final int index;
  final double centerFrequencyHz;
  final double gainDb;
  final double minDb;
  final double maxDb;

  String get frequencyLabel {
    if (centerFrequencyHz >= 1000) {
      final khz = centerFrequencyHz / 1000.0;
      return khz == khz.roundToDouble()
          ? '${khz.round()} kHz'
          : '${khz.toStringAsFixed(1)} kHz';
    }
    return '${centerFrequencyHz.round()} Hz';
  }
}

/// Configuración persistible de efectos y comportamiento avanzado de audio.
class AudioEffectsConfig {
  const AudioEffectsConfig({
    this.equalizerEnabled = false,
    this.presetId = 'normal',
    this.customBandGainsDb = const [0, 0, 0, 0, 0],
    this.loudnessBoostEnabled = false,
    this.loudnessGainDb = 0.0,
    this.speed = 1.0,
    this.pitch = 1.0,
    this.crossfadeSeconds = 0,
    this.fadeOnPauseResume = true,
    this.gaplessEnabled = true,
  });

  final bool equalizerEnabled;
  final String presetId;
  final List<double> customBandGainsDb;
  final bool loudnessBoostEnabled;

  /// Ganancia real aplicada por `AndroidLoudnessEnhancer` (0.0 a 12.0 dB).
  final double loudnessGainDb;

  /// Velocidad de reproducción real (`0.5` a `2.0`).
  final double speed;

  /// Tono de reproducción real (`0.5` a `2.0`).
  final double pitch;

  /// Crossfade configurable entre `0` y `12` segundos.
  final int crossfadeSeconds;

  /// Entrada y salida gradual del volumen al pausar/reanudar.
  final bool fadeOnPauseResume;

  /// Transición continua sin pausa artificial entre pistas.
  final bool gaplessEnabled;

  AudioEffectsConfig copyWith({
    bool? equalizerEnabled,
    String? presetId,
    List<double>? customBandGainsDb,
    bool? loudnessBoostEnabled,
    double? loudnessGainDb,
    double? speed,
    double? pitch,
    int? crossfadeSeconds,
    bool? fadeOnPauseResume,
    bool? gaplessEnabled,
  }) {
    return AudioEffectsConfig(
      equalizerEnabled: equalizerEnabled ?? this.equalizerEnabled,
      presetId: presetId ?? this.presetId,
      customBandGainsDb: customBandGainsDb ?? this.customBandGainsDb,
      loudnessBoostEnabled: loudnessBoostEnabled ?? this.loudnessBoostEnabled,
      loudnessGainDb: loudnessGainDb ?? this.loudnessGainDb,
      speed: speed ?? this.speed,
      pitch: pitch ?? this.pitch,
      crossfadeSeconds: crossfadeSeconds ?? this.crossfadeSeconds,
      fadeOnPauseResume: fadeOnPauseResume ?? this.fadeOnPauseResume,
      gaplessEnabled: gaplessEnabled ?? this.gaplessEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
    'equalizerEnabled': equalizerEnabled,
    'presetId': presetId,
    'customBandGainsDb': customBandGainsDb,
    'loudnessBoostEnabled': loudnessBoostEnabled,
    'loudnessGainDb': loudnessGainDb,
    'speed': speed,
    'pitch': pitch,
    'crossfadeSeconds': crossfadeSeconds,
    'fadeOnPauseResume': fadeOnPauseResume,
    'gaplessEnabled': gaplessEnabled,
  };

  String toJsonString() => jsonEncode(toJson());

  static AudioEffectsConfig fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const AudioEffectsConfig();
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final gains =
          (map['customBandGainsDb'] as List<dynamic>?)
              ?.map((e) => (e as num).toDouble())
              .toList() ??
          const [0.0, 0.0, 0.0, 0.0, 0.0];
      return AudioEffectsConfig(
        equalizerEnabled: (map['equalizerEnabled'] as bool?) ?? false,
        presetId: (map['presetId'] as String?) ?? 'normal',
        customBandGainsDb: gains,
        loudnessBoostEnabled: (map['loudnessBoostEnabled'] as bool?) ?? false,
        loudnessGainDb: ((map['loudnessGainDb'] as num?)?.toDouble() ?? 0.0)
            .clamp(0, 12),
        speed: ((map['speed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0),
        pitch: ((map['pitch'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0),
        crossfadeSeconds: ((map['crossfadeSeconds'] as num?)?.toInt() ?? 0)
            .clamp(0, 12),
        fadeOnPauseResume: (map['fadeOnPauseResume'] as bool?) ?? true,
        gaplessEnabled: (map['gaplessEnabled'] as bool?) ?? true,
      );
    } catch (_) {
      return const AudioEffectsConfig();
    }
  }
}
