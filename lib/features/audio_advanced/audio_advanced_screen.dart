import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_effects_state.dart';
import '../../core/audio/player_provider.dart';
import '../library/models/library_models.dart';
import '../personalization/providers/personalization_provider.dart';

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
    final state = ref.watch(playerStateProvider);
    final strings = ref.watch(appStringsProvider);
    final handler = ref.read(audioHandlerProvider);
    final effects = state.effects;
    final supportsEq = handler.isHardwareEqualizerSupported;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          strings.tr(
            'Audio avanzado y ecualizador',
            'Advanced audio & equalizer',
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _SectionCard(
            title: strings.tr('Ecualizador', 'Equalizer'),
            subtitle: supportsEq
                ? strings.tr(
                    'Procesamiento de audio nativo de Android',
                    'Native Android audio processing',
                  )
                : strings.tr(
                    'El ecualizador nativo solo está disponible en Android. En este dispositivo se mantienen activos velocidad, crossfade, A–B y temporizador.',
                    'The native equalizer is only available on Android. Speed, crossfade, A–B loop, and sleep timer remain active on this device.',
                  ),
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
                              label: Text(strings.translate(preset.name)),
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
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            strings.tr(
                              'Leyendo bandas de audio...',
                              'Reading audio bands...',
                            ),
                          ),
                        )
                      else if (_bands.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Text(
                            strings.tr(
                              'Inicia la reproducción de una canción para activar las bandas del ecualizador.',
                              'Start playing a song to activate the equalizer bands.',
                            ),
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

          if (supportsEq) ...[
            _SectionCard(
              title: strings.tr(
                'Refuerzo de sonoridad (Loudness)',
                'Loudness boost',
              ),
              subtitle: strings.tr(
                'Incrementa el volumen de salida de forma nativa',
                'Boosts output volume natively',
              ),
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

          _SectionCard(
            title: strings.tr('Velocidad y tono', 'Speed & pitch'),
            subtitle: strings.tr(
              'Control en tiempo real de la reproducción',
              'Real-time playback control',
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 82,
                      child: Text(strings.tr('Velocidad', 'Speed')),
                    ),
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
                    SizedBox(
                      width: 82,
                      child: Text(strings.tr('Tono', 'Pitch')),
                    ),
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
                    child: Text(
                      strings.tr('Restablecer a 1.0x', 'Reset to 1.0x'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          _SectionCard(
            title: strings.tr('Transiciones de audio', 'Audio transitions'),
            subtitle: strings.tr(
              'Crossfade configurable entre 0 y 12 segundos',
              'Configurable crossfade between 0 and 12 seconds',
            ),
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
                  title: Text(
                    strings.tr(
                      'Entrada y salida gradual de volumen',
                      'Gradual volume fade in/out',
                    ),
                  ),
                  subtitle: Text(
                    strings.tr(
                      'Suaviza el volumen al pausar y reanudar',
                      'Smooths volume when pausing and resuming',
                    ),
                  ),
                  value: effects.fadeOnPauseResume,
                  onChanged: (v) => handler.setFadeOnPauseResume(v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    strings.tr(
                      'Reproducción sin pausas (Gapless)',
                      'Gapless playback',
                    ),
                  ),
                  subtitle: Text(
                    strings.tr(
                      'Evita silencios innecesarios al pasar a la siguiente pista',
                      'Avoids unnecessary silence when moving to the next track',
                    ),
                  ),
                  value: effects.gaplessEnabled,
                  onChanged: (v) => handler.setGaplessEnabled(v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          _SectionCard(
            title: strings.tr('Repetición A–B', 'A–B Loop'),
            subtitle: state.isAbLoopActive
                ? strings.tr(
                    'Bucle activo: ${formatDurationMs(state.abLoopStart!.inMilliseconds)} → ${formatDurationMs(state.abLoopEnd!.inMilliseconds)}',
                    'Active loop: ${formatDurationMs(state.abLoopStart!.inMilliseconds)} → ${formatDurationMs(state.abLoopEnd!.inMilliseconds)}',
                  )
                : strings.tr(
                    'Marca dos puntos de la canción actual para repetir ese fragmento',
                    'Mark two points in the current song to repeat that section',
                  ),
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
                          ? strings.tr('Marcar punto A', 'Set point A')
                          : 'A: ${formatDurationMs(state.abLoopStart!.inMilliseconds)}',
                    ),
                  ),
                  FilledButton.tonal(
                    onPressed: state.hasTrack && state.abLoopStart != null
                        ? () => handler.setAbLoopPointB()
                        : null,
                    child: Text(
                      state.abLoopEnd == null
                          ? strings.tr('Marcar punto B', 'Set point B')
                          : 'B: ${formatDurationMs(state.abLoopEnd!.inMilliseconds)}',
                    ),
                  ),
                  if (state.abLoopStart != null || state.abLoopEnd != null)
                    OutlinedButton(
                      onPressed: () => handler.clearAbLoop(),
                      child: Text(strings.tr('Limpiar A–B', 'Clear A–B')),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          _SectionCard(
            title: strings.tr('Temporizador de apagado', 'Sleep timer'),
            subtitle: state.isSleepTimerActive
                ? (state.sleepTimerRemaining != null
                      ? strings.tr(
                          'Se pausará en ${formatDurationMs(state.sleepTimerRemaining!.inMilliseconds)}',
                          'Pausing in ${formatDurationMs(state.sleepTimerRemaining!.inMilliseconds)}',
                        )
                      : strings.translate(state.sleepTimerMode.label))
                : strings.tr(
                    'Detiene la música automáticamente cuando elijas',
                    'Automatically stops music whenever you choose',
                  ),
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
                    label: Text(
                      strings.tr('Al terminar canción', 'End of song'),
                    ),
                    onPressed: () =>
                        handler.setSleepTimerMode(SleepTimerMode.endOfTrack),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.queue_music_rounded, size: 16),
                    label: Text(strings.tr('Al terminar cola', 'End of queue')),
                    onPressed: () =>
                        handler.setSleepTimerMode(SleepTimerMode.endOfPlaylist),
                  ),
                  if (state.isSleepTimerActive)
                    ActionChip(
                      avatar: const Icon(Icons.close_rounded, size: 16),
                      label: Text(strings.tr('Cancelar', 'Cancel')),
                      onPressed: () => handler.cancelSleepTimer(),
                    ),
                ],
              ),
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
