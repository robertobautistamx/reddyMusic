import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/animations/motion_effects.dart';
import '../models/personalization_models.dart';
import '../providers/personalization_provider.dart';

class MotionGalleryScreen extends ConsumerStatefulWidget {
  const MotionGalleryScreen({super.key});

  @override
  ConsumerState<MotionGalleryScreen> createState() =>
      _MotionGalleryScreenState();
}

enum _MotionSurface {
  trackChange('Cambio de canción', 'Track change'),
  library('Biblioteca', 'Library'),
  home('Pantalla de inicio', 'Home screen'),
  playerOpen('Apertura reproductor', 'Player open'),
  navigation('Navegación', 'Navigation');

  const _MotionSurface(this.labelEs, this.labelEn);
  final String labelEs;
  final String labelEn;
}

class _MotionGalleryScreenState extends ConsumerState<MotionGalleryScreen> {
  final PageController _previewController = PageController(
    viewportFraction: 0.62,
    initialPage: 1,
  );
  _MotionSurface _surface = _MotionSurface.trackChange;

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
    final strings = ref.watch(appStringsProvider);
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
      appBar: AppBar(
        title: Text(strings.tr('Efectos de movimiento', 'Motion effects')),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in _MotionSurface.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(strings.tr(s.labelEs, s.labelEn)),
                      selected: _surface == s,
                      onSelected: (_) => setState(() => _surface = s),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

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
                          '${strings.tr('Vista previa', 'Preview')} · ${strings.translate(selectedEffect.label)}',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        strings.tr('Desliza →', 'Swipe →'),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 164,
                    child: PageView.builder(
                      controller: _previewController,
                      itemCount: sampleColors.length,
                      itemBuilder: (context, index) {
                        final card = Container(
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
                                  strings.tr(
                                    'Pista ${index + 1}',
                                    'Track ${index + 1}',
                                  ),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 10,
                          ),
                          child: AnimatedBuilder(
                            animation: _previewController,
                            child: card,
                            builder: (context, child) {
                              final page =
                                  _previewController.positions.length == 1 &&
                                      _previewController
                                          .position
                                          .hasContentDimensions
                                  ? (_previewController.page ?? 1.0)
                                  : 1.0;
                              return MotionEffects.transformPageItem(
                                context: context,
                                effect: selectedEffect,
                                prefs: motion,
                                delta: page - index,
                                reduceMotion: prefs.reduceHeavyEffects,
                                child: child ?? const SizedBox.shrink(),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.translate(selectedEffect.description),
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
              'Efectos fluidos y ligeros',
              'Smooth and lightweight effects',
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
              for (final effect in ScrollEffectType.curatedLightEffects)
                ChoiceChip(
                  label: Text(strings.translate(effect.label)),
                  selected: selectedEffect == effect,
                  onSelected: (_) => notifier.modify(
                    (c) => c.copyWith(motion: _withEffect(c.motion, effect)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.tr('Ajustes de movimiento', 'Motion settings'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  _ParamSlider(
                    label: strings.tr('Intensidad', 'Intensity'),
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
                    label: strings.tr('Velocidad', 'Speed'),
                    value: motion.speed,
                    min: 0.5,
                    max: 2.0,
                    display: '${motion.speed.toStringAsFixed(1)}x',
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(motion: c.motion.copyWith(speed: v)),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      strings.tr(
                        'Reducir animaciones (ahorro de batería)',
                        'Reduce animations (battery saver)',
                      ),
                    ),
                    value: prefs.batterySaverMode,
                    onChanged: (v) =>
                        notifier.modify((c) => c.copyWith(batterySaverMode: v)),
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
