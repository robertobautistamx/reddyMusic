import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../player/widgets/music_visualizer.dart';
import '../models/personalization_models.dart';
import '../providers/personalization_provider.dart';
import 'advanced_color_picker_dialog.dart';

/// Estudio de Visualizadores Musicales Premium (gratis por ahora) con
/// vista previa en tiempo real para los 8 estilos.
class VisualizerStudioScreen extends ConsumerWidget {
  const VisualizerStudioScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final prefs = ref.watch(activePersonalizationProvider);
    final viz = prefs.visualizer;
    final notifier = ref.read(personalizationProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: const Text('Visualizadores musicales')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // --- Vista previa en vivo ---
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
                          'Vista previa · ${viz.style.label}',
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
                      isPlaying: true,
                      accentColor: cs.primary,
                      reduceMotion: false,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Animación reactiva estilizada: no solicita acceso al micrófono y se detiene automáticamente al pausar la música o minimizar la aplicación.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // --- Los 8 estilos ---
          Text(
            'Estilos disponibles',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final style in VisualizerStyle.values)
                ChoiceChip(
                  label: Text(style.label),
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

          // --- Parámetros ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Color del visualizador'),
                    subtitle: Text(
                      viz.customColor == null
                          ? 'Hereda color dinámico de portada / tema'
                          : 'Color personalizado',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (viz.customColor != null)
                          IconButton(
                            tooltip: 'Usar color automático',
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
                              title: 'Color del visualizador',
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
                    label: 'Intensidad',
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
                    label: 'Velocidad',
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
                    label: 'Tamaño',
                    value: viz.height,
                    min: 40,
                    max: 128,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        visualizer: c.visualizer.copyWith(height: v),
                      ),
                    ),
                  ),
                  _VizSlider(
                    label: 'Opacidad',
                    value: viz.opacity,
                    min: 0.25,
                    max: 1.0,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        visualizer: c.visualizer.copyWith(opacity: v),
                      ),
                    ),
                  ),
                  _VizSlider(
                    label: 'Sensibilidad',
                    value: viz.sensitivity,
                    min: 0.2,
                    max: 1.0,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        visualizer: c.visualizer.copyWith(sensitivity: v),
                      ),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Mostrar detrás de la portada'),
                    value: viz.behindCover,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        visualizer: c.visualizer.copyWith(behindCover: v),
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
