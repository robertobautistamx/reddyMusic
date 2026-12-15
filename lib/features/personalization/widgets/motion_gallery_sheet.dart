import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/animations/motion_effects.dart';
import '../models/personalization_models.dart';
import '../providers/personalization_provider.dart';

/// Galería interactiva de los **18 efectos de Scroll y Motion Design**.
///
/// Permite probar cada efecto deslizando un carrusel real antes de aplicarlo,
/// ajustar intensidad, velocidad, duración, dirección, profundidad y desenfoque,
/// y asignar efectos independientes a Biblioteca, Inicio, Cambio de canción,
/// Apertura del reproductor y Navegación.
class MotionGalleryScreen extends ConsumerStatefulWidget {
  const MotionGalleryScreen({super.key});

  @override
  ConsumerState<MotionGalleryScreen> createState() =>
      _MotionGalleryScreenState();
}

enum _MotionSurface {
  trackChange('Cambio de canción'),
  library('Biblioteca'),
  home('Pantalla de inicio'),
  playerOpen('Apertura reproductor'),
  navigation('Navegación');

  const _MotionSurface(this.label);
  final String label;
}

class _MotionGalleryScreenState extends ConsumerState<MotionGalleryScreen> {
  final PageController _previewController = PageController(
    viewportFraction: 0.62,
    initialPage: 1,
  );
  double _previewPage = 1.0;
  _MotionSurface _surface = _MotionSurface.trackChange;

  @override
  void initState() {
    super.initState();
    _previewController.addListener(() {
      if (mounted && _previewController.hasClients) {
        setState(() => _previewPage = _previewController.page ?? 1.0);
      }
    });
  }

  @override
  void dispose() {
    _previewController.dispose();
    super.dispose();
  }

  ScrollEffectType _effectForSurface(MotionPreferences m) => switch (_surface) {
    _MotionSurface.trackChange => m.trackChangeEffect,
    _MotionSurface.library => m.libraryEffect,
    _MotionSurface.home => m.homeEffect,
    _MotionSurface.playerOpen => m.playerOpenEffect,
    _MotionSurface.navigation => m.navigationEffect,
  };

  MotionPreferences _withEffect(MotionPreferences m, ScrollEffectType e) =>
      switch (_surface) {
        _MotionSurface.trackChange => m.copyWith(trackChangeEffect: e),
        _MotionSurface.library => m.copyWith(libraryEffect: e),
        _MotionSurface.home => m.copyWith(homeEffect: e),
        _MotionSurface.playerOpen => m.copyWith(playerOpenEffect: e),
        _MotionSurface.navigation => m.copyWith(navigationEffect: e),
      };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final prefs = ref.watch(activePersonalizationProvider);
    final motion = prefs.motion;
    final selectedEffect = _effectForSurface(motion);
    final notifier = ref.read(personalizationProvider.notifier);

    const sampleColors = [
      Color(0xFFE0483E),
      Color(0xFF2B8CEE),
      Color(0xFF1DB981),
      Color(0xFF9C6BFF),
      Color(0xFFF37A3A),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Motion Design y efectos de scroll')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // --- Selector de superficie ---
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in _MotionSurface.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(s.label),
                      selected: _surface == s,
                      onSelected: (_) => setState(() => _surface = s),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // --- Vista previa interactiva (deslizable) ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Vista previa interactiva · ${selectedEffect.label}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const Text('Desliza →', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 164,
                    child: PageView.builder(
                      controller: _previewController,
                      itemCount: sampleColors.length,
                      itemBuilder: (context, index) {
                        final delta = _previewPage - index;
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          child: MotionEffects.transformPageItem(
                            context: context,
                            effect: selectedEffect,
                            prefs: motion,
                            delta: delta,
                            child: Container(
                              decoration: BoxDecoration(
                                color: sampleColors[index],
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.album_rounded,
                                      size: 42,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Pista ${index + 1}',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    selectedEffect.description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // --- Galería de los 18 efectos ---
          Text(
            '18 efectos disponibles',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final effect in ScrollEffectType.values)
                ChoiceChip(
                  label: Text(effect.label),
                  selected: selectedEffect == effect,
                  onSelected: (_) => notifier.modify(
                    (c) => c.copyWith(motion: _withEffect(c.motion, effect)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),

          // --- Controles de ajuste fino ---
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Parámetros de movimiento',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  _ParamSlider(
                    label: 'Intensidad',
                    value: motion.intensity,
                    min: 0.1,
                    max: 1.0,
                    display: '${(motion.intensity * 100).round()}%',
                    onChanged: (v) => notifier.modify(
                      (c) =>
                          c.copyWith(motion: c.motion.copyWith(intensity: v)),
                    ),
                  ),
                  _ParamSlider(
                    label: 'Velocidad',
                    value: motion.speed,
                    min: 0.5,
                    max: 2.0,
                    display: '${motion.speed.toStringAsFixed(1)}x',
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(motion: c.motion.copyWith(speed: v)),
                    ),
                  ),
                  _ParamSlider(
                    label: 'Duración',
                    value: motion.durationMs.toDouble(),
                    min: 120,
                    max: 650,
                    display: '${motion.durationMs} ms',
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        motion: c.motion.copyWith(durationMs: v.round()),
                      ),
                    ),
                  ),
                  _ParamSlider(
                    label: 'Profundidad',
                    value: motion.depth,
                    min: 0.0,
                    max: 1.0,
                    display: '${(motion.depth * 100).round()}%',
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(motion: c.motion.copyWith(depth: v)),
                    ),
                  ),
                  _ParamSlider(
                    label: 'Desenfoque',
                    value: motion.blurAmount,
                    min: 0.0,
                    max: 28.0,
                    display: '${motion.blurAmount.round()} px',
                    onChanged: (v) => notifier.modify(
                      (c) =>
                          c.copyWith(motion: c.motion.copyWith(blurAmount: v)),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Invertir dirección del efecto'),
                    value: motion.reverseDirection,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(
                        motion: c.motion.copyWith(reverseDirection: v),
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

class _ParamSlider extends StatelessWidget {
  const _ParamSlider({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.display,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double min;
  final double max;
  final String display;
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
        SizedBox(width: 52, child: Text(display, textAlign: TextAlign.end)),
      ],
    );
  }
}
