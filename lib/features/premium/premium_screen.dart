import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../audio_advanced/audio_advanced_screen.dart';
import '../personalization/personalization_screen.dart';
import '../personalization/widgets/motion_gallery_sheet.dart';
import '../personalization/widgets/visualizer_studio_sheet.dart';
import '../wrapped/wrapped_screen.dart';
import 'feature_access_service.dart';

/// Apartado **Premium — Temporalmente Gratis**.
///
/// Muestra todas las funciones avanzadas desbloqueadas gratuitamente bajo la
/// etiqueta discreta **"Premium · Gratis por ahora"**, sin cobros, anuncios
/// ni bloqueos artificiales, administrado de forma centralizada por
/// [FeatureAccessService].
class PremiumScreen extends ConsumerWidget {
  const PremiumScreen({super.key});

  void _openFeature(BuildContext context, PremiumFeature feature) {
    final Widget destination = switch (feature) {
      PremiumFeature.advancedAnimations ||
      PremiumFeature.scrollEffects ||
      PremiumFeature.effects3D => const MotionGalleryScreen(),
      PremiumFeature.exclusiveThemes => const PersonalizationScreen(
        initialTab: 0,
      ),
      PremiumFeature.advancedColors => const PersonalizationScreen(
        initialTab: 1,
      ),
      PremiumFeature.animatedBackgrounds => const PersonalizationScreen(
        initialTab: 2,
      ),
      PremiumFeature.specialPlayerDesigns ||
      PremiumFeature.coverStyles => const PersonalizationScreen(initialTab: 3),
      PremiumFeature.advancedMiniPlayer => const PersonalizationScreen(
        initialTab: 8,
      ),
      PremiumFeature.musicVisualizers => const VisualizerStudioScreen(),
      PremiumFeature.detailedStatistics => const WrappedScreen(),
      PremiumFeature.advancedAudio => const AudioAdvancedScreen(),
    };

    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => destination));
  }

  IconData _iconFor(PremiumFeature f) => switch (f) {
    PremiumFeature.advancedAnimations => Icons.animation_rounded,
    PremiumFeature.scrollEffects => Icons.swipe_vertical_rounded,
    PremiumFeature.exclusiveThemes => Icons.dark_mode_rounded,
    PremiumFeature.advancedColors => Icons.color_lens_rounded,
    PremiumFeature.musicVisualizers => Icons.graphic_eq_rounded,
    PremiumFeature.specialPlayerDesigns => Icons.album_rounded,
    PremiumFeature.animatedBackgrounds => Icons.blur_on_rounded,
    PremiumFeature.coverStyles => Icons.grid_view_rounded,
    PremiumFeature.effects3D => Icons.view_in_ar_rounded,
    PremiumFeature.advancedMiniPlayer => Icons.dock_rounded,
    PremiumFeature.detailedStatistics => Icons.insights_rounded,
    PremiumFeature.advancedAudio => Icons.equalizer_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final access = ref.watch(featureAccessServiceProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Premium')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // --- Cabecera elegante diferenciada ---
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [cs.primary.withAlpha(42), cs.surfaceContainerLow],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: cs.primary.withAlpha(90)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    access.badgeLabel,
                    style: TextStyle(
                      color: cs.onPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Experiencia Reddy Music completa',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Todas las funciones de personalización, Motion Design, visualizadores, audio avanzado y estadísticas están activas y sin límites por ahora.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // --- Catálogo de 12 funciones Premium ---
          for (final feature in PremiumFeature.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openFeature(context, feature),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: cs.primaryContainer.withAlpha(140),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            _iconFor(feature),
                            color: cs.primary,
                            size: 23,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      feature.title,
                                      style: theme.textTheme.titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: cs.surfaceContainerHigh,
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Text(
                                      access.isFeatureEnabled(feature)
                                          ? 'Activo'
                                          : 'Premium',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: cs.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 3),
                              Text(
                                feature.description,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
