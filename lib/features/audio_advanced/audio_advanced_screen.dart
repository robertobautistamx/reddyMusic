import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_effects_state.dart';
import '../../core/audio/player_provider.dart';
import '../library/models/library_models.dart';

/// Pantalla de Audio Avanzado real:
/// - Ecualizador hardware real en Android (`AndroidEqualizer`) con 12 presets + bandas editables.
/// - Refuerzo de volumen / graves real (`AndroidLoudnessEnhancer` en Android).
/// - Velocidad de reproducción (`0.5x – 2.0x`) y Tono (`0.5x – 2.0x`).
/// - Crossfade real configurable (`0 – 12 s`), Fade en pausa/reanudar y Gapless.
/// - Repetición A–B real con marcadores.
/// - Temporizador de apagado (minutos, fin de canción o fin de cola).
///
/// No incluye controles decorativos falsos: si una plataforma no expone
/// ecualizador hardware o balance estéreo L/R nativo, se documenta claramente.
class AudioAdvancedScreen extends ConsumerStatefulWidget {
  const AudioAdvancedScreen({super.key});

  @override
  ConsumerState<AudioAdvancedScreen> createState() =>
      _AudioAdvancedScreenState();
}

class _AudioAdvancedScreenState extends ConsumerState<AudioAdvancedScreen> {
  List<HardwareEqBand> _bands = const [];
  bool _loadingBands = true;

  @override
  void initState() {
    super.initState();
    _loadHardwareBands();
  }

  Future<void> _loadHardwareBands() async {
    final handler = ref.read(audioHandlerProvider);
    final bands = await handler.getHardwareEqualizerBands();
    if (mounted) {
      setState(() {
        _bands = bands;
        _loadingBands = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final state = ref.watch(playerStateProvider);
    final handler = ref.read(audioHandlerProvider);
    final effects = state.effects;
    final supportsEq = handler.isHardwareEqualizerSupported;

    return Scaffold(
      appBar: AppBar(title: const Text('Audio avanzado y ecualizador')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // --- 1. Ecualizador hardware ---
          _SectionCard(
            title: 'Ecualizador',
            subtitle: supportsEq
                ? 'Procesamiento DSP nativo de Android (AndroidEqualizer)'
                : 'El ecualizador hardware nativo solo está disponible en Android. En este dispositivo se mantienen activos velocidad, crossfade, A–B y temporizador.',
            trailing: supportsEq
                ? Switch(
                    value: effects.equalizerEnabled,
                    onChanged: (v) async {
                      await handler.setEqualizerEnabled(v);
                      await _loadHardwareBands();
                    },
                  )
                : null,
            child: supportsEq
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (final preset in EqualizerPreset.defaults)
                            ChoiceChip(
                              label: Text(preset.name),
                              selected: effects.presetId == preset.id,
                              onSelected: (_) async {
                                await handler.selectEqualizerPreset(preset.id);
                                await _loadHardwareBands();
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_loadingBands)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text('Leyendo bandas de hardware...'),
                        )
                      else if (_bands.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            'Inicia la reproducción de una canción para activar las bandas de hardware del dispositivo.',
                          ),
                        )
                      else
                        SizedBox(
                          height: 195,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              for (var i = 0; i < _bands.length; i++)
                                _EqBandSlider(
                                  band: _bands[i],
                                  enabled: effects.equalizerEnabled,
                                  value: i < effects.customBandGainsDb.length
                                      ? effects.customBandGainsDb[i].clamp(
                                          _bands[i].minDb,
                                          _bands[i].maxDb,
                                        )
                                      : _bands[i].gainDb,
                                  onChanged: (val) async {
                                    await handler.setEqualizerBandGain(i, val);
                                  },
                                ),
                            ],
                          ),
                        ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
          const SizedBox(height: 12),

          // --- 2. Refuerzo de volumen / normalización (AndroidLoudnessEnhancer) ---
          if (supportsEq) ...[
            _SectionCard(
              title: 'Refuerzo de sonoridad (Loudness)',
              subtitle:
                  'Incrementa la ganancia real de salida mediante AndroidLoudnessEnhancer',
              trailing: Switch(
                value: effects.loudnessBoostEnabled,
                onChanged: (v) => handler.setLoudnessBoost(enabled: v),
              ),
              child: Slider(
                value: effects.loudnessGainDb,
                min: 0,
                max: 12,
                divisions: 24,
                label: '+${effects.loudnessGainDb.toStringAsFixed(1)} dB',
                onChanged: effects.loudnessBoostEnabled
                    ? (v) => handler.setLoudnessBoost(gainDb: v)
                    : null,
              ),
            ),
            const SizedBox(height: 12),
          ],

          // --- 3. Velocidad y Tono ---
          _SectionCard(
            title: 'Velocidad y tono',
            subtitle: 'Control en tiempo real del motor de reproducción',
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: 82, child: Text('Velocidad')),
                    Expanded(
                      child: Slider(
                        value: effects.speed,
                        min: 0.5,
                        max: 2.0,
                        divisions: 30,
                        label: '${effects.speed.toStringAsFixed(2)}x',
                        onChanged: (v) => handler.setSpeed(v),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        '${effects.speed.toStringAsFixed(2)}x',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    const SizedBox(width: 82, child: Text('Tono')),
                    Expanded(
                      child: Slider(
                        value: effects.pitch,
                        min: 0.5,
                        max: 2.0,
                        divisions: 30,
                        label: '${effects.pitch.toStringAsFixed(2)}x',
                        onChanged: (v) => handler.setPitch(v),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        '${effects.pitch.toStringAsFixed(2)}x',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () async {
                      await handler.setSpeed(1.0);
                      await handler.setPitch(1.0);
                    },
                    child: const Text('Restablecer a 1.0x'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // --- 4. Crossfade, Fade gradual y Gapless ---
          _SectionCard(
            title: 'Transiciones de audio',
            subtitle: 'Crossfade configurable entre 0 y 12 segundos',
            child: Column(
              children: [
                Row(
                  children: [
                    const SizedBox(width: 82, child: Text('Crossfade')),
                    Expanded(
                      child: Slider(
                        value: effects.crossfadeSeconds.toDouble(),
                        min: 0,
                        max: 12,
                        divisions: 12,
                        label: '${effects.crossfadeSeconds} s',
                        onChanged: (v) =>
                            handler.setCrossfadeSeconds(v.round()),
                      ),
                    ),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${effects.crossfadeSeconds}s',
                        textAlign: TextAlign.end,
                      ),
                    ),
                  ],
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Entrada y salida gradual de volumen'),
                  subtitle: const Text(
                    'Suaviza el volumen al pausar y reanudar',
                  ),
                  value: effects.fadeOnPauseResume,
                  onChanged: (v) => handler.setFadeOnPauseResume(v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reproducción sin pausas (Gapless)'),
                  subtitle: const Text(
                    'Evita silencios innecesarios al pasar a la siguiente pista',
                  ),
                  value: effects.gaplessEnabled,
                  onChanged: (v) => handler.setGaplessEnabled(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // --- 5. Repetición A–B ---
          _SectionCard(
            title: 'Repetición A–B',
            subtitle: state.isAbLoopActive
                ? 'Bucle activo: ${formatDurationMs(state.abLoopStart!.inMilliseconds)} → ${formatDurationMs(state.abLoopEnd!.inMilliseconds)}'
                : 'Marca dos puntos de la canción actual para repetir ese fragmento',
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.tonal(
                    onPressed: state.hasTrack
                        ? () => handler.setAbLoopPointA()
                        : null,
                    child: Text(
                      state.abLoopStart == null
                          ? 'Marcar punto A'
                          : 'A: ${formatDurationMs(state.abLoopStart!.inMilliseconds)}',
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: state.hasTrack && state.abLoopStart != null
                        ? () => handler.setAbLoopPointB()
                        : null,
                    child: Text(
                      state.abLoopEnd == null
                          ? 'Marcar punto B'
                          : 'B: ${formatDurationMs(state.abLoopEnd!.inMilliseconds)}',
                    ),
                  ),
                  if (state.abLoopStart != null || state.abLoopEnd != null)
                    OutlinedButton(
                      onPressed: () => handler.clearAbLoop(),
                      child: const Text('Limpiar A–B'),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // --- 6. Temporizador de apagado ---
          _SectionCard(
            title: 'Temporizador de apagado',
            subtitle: state.isSleepTimerActive
                ? (state.sleepTimerRemaining != null
                      ? 'Se pausará en ${formatDurationMs(state.sleepTimerRemaining!.inMilliseconds)}'
                      : state.sleepTimerMode.label)
                : 'Detiene la música automáticamente cuando elijas',
            child: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mins in const [10, 15, 30, 45, 60])
                    ActionChip(
                      label: Text('$mins min'),
                      onPressed: () => handler.setSleepTimerDuration(
                        Duration(minutes: mins),
                      ),
                    ),
                  ActionChip(
                    avatar: const Icon(Icons.music_note_rounded, size: 16),
                    label: const Text('Al terminar canción'),
                    onPressed: () =>
                        handler.setSleepTimerMode(SleepTimerMode.endOfTrack),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.queue_music_rounded, size: 16),
                    label: const Text('Al terminar cola'),
                    onPressed: () =>
                        handler.setSleepTimerMode(SleepTimerMode.endOfPlaylist),
                  ),
                  if (state.isSleepTimerActive)
                    ActionChip(
                      avatar: const Icon(Icons.close_rounded, size: 16),
                      label: const Text('Cancelar'),
                      onPressed: () => handler.cancelSleepTimer(),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // --- Nota honesta de limitaciones técnicas ---
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cs.outlineVariant.withAlpha(70)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: cs.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Nota técnica: El balance estéreo independiente izquierdo/derecho no está expuesto nativamente por el motor just_audio en todas las plataformas, por lo que no se incluye un control simulado.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _EqBandSlider extends StatelessWidget {
  const _EqBandSlider({
    required this.band,
    required this.enabled,
    required this.value,
    required this.onChanged,
  });

  final HardwareEqBand band;
  final bool enabled;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          '${value >= 0 ? '+' : ''}${value.toStringAsFixed(0)}',
          style: Theme.of(context).textTheme.labelSmall,
        ),
        Expanded(
          child: RotatedBox(
            quarterTurns: 3,
            child: Slider(
              value: value.clamp(band.minDb, band.maxDb),
              min: band.minDb,
              max: band.maxDb,
              onChanged: enabled ? onChanged : null,
            ),
          ),
        ),
        Text(
          band.frequencyLabel,
          style: Theme.of(context).textTheme.labelSmall,
        ),
      ],
    );
  }
}
