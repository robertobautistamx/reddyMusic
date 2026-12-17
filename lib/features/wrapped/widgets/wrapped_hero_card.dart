import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../personalization/providers/personalization_provider.dart';
import '../models/wrapped_models.dart';

class WrappedHeroCard extends ConsumerWidget {
  const WrappedHeroCard({
    super.key,
    required this.report,
    required this.periodLabel,
  });

  final WrappedReport report;
  final String periodLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final startColor = isDark
        ? const Color(0xFF9E1F1A)
        : const Color(0xFFD93830);
    final endColor = isDark ? const Color(0xFF2B1325) : const Color(0xFF7B1F4B);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [startColor, endColor],
        ),
        boxShadow: [
          BoxShadow(
            color: colorScheme.primary.withAlpha(45),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withAlpha(36),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  size: 15,
                  color: Colors.white,
                ),
                const SizedBox(width: 6),
                Text(
                  'REDDY PULSE · ${periodLabel.toUpperCase()}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            strings.tr('Tiempo total escuchado', 'Total listening time'),
            style: theme.textTheme.titleSmall?.copyWith(
              color: Colors.white.withAlpha(220),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),

          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: report.totalMinutes.toDouble()),
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            builder: (context, animatedMinutes, _) {
              final mins = animatedMinutes.round();
              final hours = (mins / 60).toStringAsFixed(1);
              return Wrap(
                spacing: 12,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.end,
                children: [
                  Text(
                    '$mins min',
                    style: theme.textTheme.displaySmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    '($hours h)',
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white.withAlpha(215),
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 18),

          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _HeroChip(
                icon: Icons.play_circle_outline_rounded,
                label: report.totalEvents == 1
                    ? strings.tr('1 reproducción', '1 play')
                    : strings.tr(
                        '${report.totalEvents} reproducciones',
                        '${report.totalEvents} plays',
                      ),
              ),
              _HeroChip(
                icon: Icons.music_note_rounded,
                label: report.uniqueTracksCount == 1
                    ? strings.tr('1 canción distinta', '1 unique song')
                    : strings.tr(
                        '${report.uniqueTracksCount} canciones distintas',
                        '${report.uniqueTracksCount} unique songs',
                      ),
              ),
              _HeroChip(
                icon: Icons.person_outline_rounded,
                label: report.uniqueArtistsCount == 1
                    ? strings.tr('1 artista', '1 artist')
                    : strings.tr(
                        '${report.uniqueArtistsCount} artistas',
                        '${report.uniqueArtistsCount} artists',
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroChip extends StatelessWidget {
  const _HeroChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(28),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
