import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../audio_advanced/audio_advanced_screen.dart';
import '../personalization/personalization_screen.dart';
import '../personalization/providers/personalization_provider.dart';
import '../personalization/widgets/motion_gallery_sheet.dart';
import '../personalization/widgets/visualizer_studio_sheet.dart';
import '../wrapped/wrapped_screen.dart';
import 'feature_access_service.dart';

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
      PremiumFeature.specialPlayerDesigns => const PersonalizationScreen(
        initialTab: 3,
      ),
      PremiumFeature.coverStyles => const PersonalizationScreen(initialTab: 4),
      PremiumFeature.advancedMiniPlayer => const PersonalizationScreen(
        initialTab: 8,
      ),
      PremiumFeature.musicVisualizers => const VisualizerStudioScreen(),
      PremiumFeature.detailedStatistics => const WrappedScreen(),
      PremiumFeature.advancedAudio => const AudioAdvancedScreen(),
    };

    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => destination));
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
    PremiumFeature.detailedStatistics => LucideIcons.chartColumn,
    PremiumFeature.advancedAudio => Icons.equalizer_rounded,
  };

  IconData _categoryIcon(PremiumCategory c) => switch (c) {
    PremiumCategory.soundAndStats => Icons.graphic_eq_rounded,
    PremiumCategory.appearance => Icons.palette_outlined,
    PremiumCategory.motionAndVisuals => Icons.bolt_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final access = ref.watch(featureAccessServiceProvider);
    final strings = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(title: Text(strings.tr('Premium', 'Premium'))),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        cs.primary.withAlpha(42),
                        cs.surfaceContainerLow,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: cs.primary.withAlpha(90)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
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
                              strings.translate(access.badgeLabel),
                              style: TextStyle(
                                color: cs.onPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: cs.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              strings.tr(
                                '${PremiumFeature.visibleFeatures.length} funciones activas',
                                '${PremiumFeature.visibleFeatures.length} active features',
                              ),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Text(
                        strings.tr(
                          'Todo desbloqueado para ti',
                          'Everything unlocked for you',
                        ),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.tr(
                          'Toca cualquier función para abrirla y configurarla al instante, sin pagos ni candados.',
                          'Tap any feature to open and configure it instantly, with no payments or locks.',
                        ),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                for (final category in PremiumCategory.values) ...[
                  _SectionHeader(
                    icon: _categoryIcon(category),
                    title: strings.translate(category.title),
                    subtitle: strings.translate(category.subtitle),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    margin: EdgeInsets.zero,
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final entry in PremiumFeature.forCategory(
                          category,
                        ).indexed) ...[
                          if (entry.$1 > 0)
                            Divider(
                              height: 1,
                              indent: 72,
                              endIndent: 16,
                              color: cs.outlineVariant.withAlpha(80),
                            ),
                          _FeatureRow(
                            icon: _iconFor(entry.$2),
                            title: strings.translate(entry.$2.title),
                            description: strings.translate(
                              entry.$2.description,
                            ),
                            enabled: access.isFeatureEnabled(entry.$2),
                            statusLabel: access.isFeatureEnabled(entry.$2)
                                ? strings.tr('Activo', 'Active')
                                : strings.tr('Premium', 'Premium'),
                            onTap: () => _openFeature(context, entry.$2),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 18, color: cs.primary),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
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

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({
    required this.icon,
    required this.title,
    required this.description,
    required this.enabled,
    required this.statusLabel,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool enabled;
  final String statusLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withAlpha(140),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(icon, color: cs.primary, size: 22),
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
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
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
                            statusLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                color: cs.onSurfaceVariant,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
