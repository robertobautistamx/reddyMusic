import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../player/widgets/music_visualizer.dart';
import '../models/personalization_models.dart';
import '../providers/personalization_provider.dart';
import 'advanced_color_picker_dialog.dart';

class VisualizerStudioScreen extends ConsumerWidget {
  const VisualizerStudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final prefs = ref.watch(activePersonalizationProvider);
    final strings = ref.watch(appStringsProvider);
    final viz = prefs.visualizer;
    final notifier = ref.read(personalizationProvider.notifier);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          strings.tr('Visualizadores musicales', 'Music visualizers'),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${strings.tr('Vista previa', 'Preview')} · ${strings.translate(viz.style.label)}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Switch(
                        value: viz.enabled,
                        onChanged: (v) => notifier.modify(
                          (c) => c.copyWith(
                            visualizer: c.visualizer.copyWith(enabled: v),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0E1015),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: MusicVisualizerWidget(
                      prefs: viz,
                      isPlaying: viz.enabled,
                      accentColor: cs.primary,
                      reduceMotion: prefs.reduceHeavyEffects,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    strings.tr(
                      'Optimizado a 30 fps para ahorrar batería: no usa micrófono y se pausa automáticamente al detener la música o minimizar la app.',
                      'Optimized at 30 fps to save battery: does not use the microphone and pauses automatically when music stops or the app is minimized.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          Text(
            strings.tr(
              'Estilos ligeros disponibles',
              'Available lightweight styles',
            ),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final style in VisualizerStyle.curatedLightStyles)
                ChoiceChip(
                  label: Text(strings.translate(style.label)),
                  selected: viz.style == style,
                  onSelected: (_) => notifier.modify(
                    (c) => c.copyWith(
                      visualizer: c.visualizer.copyWith(
                        style: style,
                        enabled: true,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      strings.tr('Color del visualizador', 'Visualizer color'),
                    ),
                    subtitle: Text(
                      viz.customColor == null
                          ? strings.tr(
                              'Hereda color dinámico de portada / tema',
                              'Inherits dynamic cover / theme color',
                            )
                          : strings.tr('Color personalizado', 'Custom color'),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (viz.customColor != null)
                          IconButton(
                            tooltip: strings.tr(
                              'Usar color automático',
                              'Use automatic color',
                            ),
                            icon: const Icon(Icons.restore_rounded, size: 19),
                            onPressed: () => notifier.modify(
                              (c) => c.copyWith(
                                visualizer: c.visualizer.copyWith(
                                  clearCustomColor: true,
                                ),
                              ),
                            ),
                          ),
                        GestureDetector(
                          onTap: () async {
                            final picked = await showAdvancedColorPickerDialog(
                              context,
                              initialColor: viz.customColor != null
                                  ? Color(viz.customColor!)
                                  : cs.primary,
                              title: strings.tr(
                                'Color del visualizador',
                                'Visualizer color',
                              ),
                              recentColors: prefs.recentColors,
                              favoriteColors: prefs.favoriteColors,
                              onToggleFavorite: notifier.toggleFavoriteColor,
                            );
                            if (picked != null) {
                              await notifier.rememberColor(picked.toARGB32());
                              await notifier.modify(
                                (c) => c.copyWith(
                                  visualizer: c.visualizer.copyWith(
                                    customColor: picked.toARGB32(),
                                  ),
                                ),
                              );
                            }
                          },
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: viz.customColor != null
                                  ? Color(viz.customColor!)
                                  : cs.primary,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: cs.outlineVariant),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _VizSlider(
                    label: strings.tr('Intensidad', 'Intensity'),
                    value: viz.intensity,
                    min: 0.2,
                    max: 1.0,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        visualizer: c.visualizer.copyWith(intensity: v),
                      ),
                    ),
                  ),
                  _VizSlider(
                    label: strings.tr('Velocidad', 'Speed'),
                    value: viz.speed,
                    min: 0.5,
                    max: 2.0,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        visualizer: c.visualizer.copyWith(speed: v),
                      ),
                    ),
                  ),
                  _VizSlider(
                    label: strings.tr('Tamaño', 'Size'),
                    value: viz.height,
                    min: 40,
                    max: 112,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        visualizer: c.visualizer.copyWith(height: v),
                      ),
                    ),
                  ),
                  _VizSlider(
                    label: strings.tr('Opacidad', 'Opacity'),
                    value: viz.opacity,
                    min: 0.25,
                    max: 1.0,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        visualizer: c.visualizer.copyWith(opacity: v),
                      ),
                    ),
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

class _VizSlider extends StatelessWidget {
  const _VizSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 86, child: Text(label)),
        Expanded(
          child: Slider(
            value: value.clamp(min, max),
            min: min,
            max: max,
            onChanged: onChanged,
          ),
        ),
      ],
    );
  }
}
