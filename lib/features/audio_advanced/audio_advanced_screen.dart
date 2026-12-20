import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/audio_effects_state.dart';
import '../../core/audio/player_provider.dart';
import '../library/models/library_models.dart';
import '../personalization/providers/personalization_provider.dart';

class AudioAdvancedScreen extends ConsumerWidget {
  const AudioAdvancedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(playerStateProvider);
    final strings = ref.watch(appStringsProvider);
    final handler = ref.read(audioHandlerProvider);
    final effects = state.effects;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          strings.tr('Audio y transiciones', 'Audio & transitions'),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _SectionCard(
                title: strings.tr('Transiciones de audio', 'Audio transitions'),
                subtitle: strings.tr(
                  'Crossfade configurable entre 0 y 12 segundos',
                  'Configurable crossfade from 0 to 12 seconds',
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 82,
                          child: Text(strings.tr('Crossfade', 'Crossfade')),
                        ),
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
                          'Fade volume in and out',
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
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _SectionCard(
                title: strings.tr('Temporizador de apagado', 'Sleep timer'),
                subtitle: state.isSleepTimerActive
                    ? (state.sleepTimerRemaining != null
                          ? strings.tr(
                              'Se pausará en ${formatDurationMs(state.sleepTimerRemaining!.inMilliseconds)}',
                              'Will pause in ${formatDurationMs(state.sleepTimerRemaining!.inMilliseconds)}',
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
                        onPressed: () => handler.setSleepTimerMode(
                          SleepTimerMode.endOfTrack,
                        ),
                      ),
                      ActionChip(
                        avatar: const Icon(Icons.queue_music_rounded, size: 16),
                        label: Text(
                          strings.tr('Al terminar cola', 'End of queue'),
                        ),
                        onPressed: () => handler.setSleepTimerMode(
                          SleepTimerMode.endOfPlaylist,
                        ),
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
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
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
            child,
          ],
        ),
      ),
    );
  }
}
