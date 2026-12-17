import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/track_cover.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../models/wrapped_models.dart';

class WrappedHighlightCards extends StatelessWidget {
  const WrappedHighlightCards({super.key, required this.report});

  final WrappedReport report;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 820 ? 2 : 1;
        final cards = [
          _PeakMonthCard(peakMonth: report.peakMonth),
          _MostRepeatedTrackCard(track: report.mostRepeatedTrack),
          _ListeningHabitCard(habit: report.habit),
          _StreakCard(maxStreakDays: report.maxStreakDays),
        ];

        if (columns == 1) {
          return Column(
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(height: 12),
                cards[i],
              ],
            ],
          );
        }

        return Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 12),
                Expanded(child: cards[1]),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: cards[2]),
                const SizedBox(width: 12),
                Expanded(child: cards[3]),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _PeakMonthCard extends ConsumerWidget {
  const _PeakMonthCard({required this.peakMonth});

  final PeakMonthStat? peakMonth;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final stat = peakMonth;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            _HighlightBadge(
              icon: Icons.calendar_month_rounded,
              background: colorScheme.primaryContainer,
              foreground: colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.tr('Mes pico', 'Peak month'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    stat != null
                        ? strings.translate(stat.monthLabel)
                        : strings.tr('Sin datos', 'No data'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (stat != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${formatListeningTime(stat.totalDurationMs)} · ${strings.tr('${stat.playCount} escuchas', '${stat.playCount} plays')}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MostRepeatedTrackCard extends ConsumerWidget {
  const _MostRepeatedTrackCard({required this.track});

  final WrappedRankedItem? track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final item = track;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            TrackCover(
              coverPath: item?.coverPath,
              size: 52,
              borderRadius: 12,
              iconSize: 24,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.tr('Canción más repetida', 'Most repeated song'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item?.title ?? strings.tr('Sin datos', 'No data'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (item != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      '${item.subtitle ?? ''} · ${item.playCount == 1 ? strings.tr('1 vez', '1 time') : strings.tr('${item.playCount} veces', '${item.playCount} times')}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListeningHabitCard extends ConsumerWidget {
  const _ListeningHabitCard({required this.habit});

  final ListeningHabitStat? habit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final stat = habit;

    final icon = switch (stat?.dominant) {
      ListeningHabit.morning => Icons.wb_sunny_rounded,
      ListeningHabit.afternoon => Icons.wb_twilight_rounded,
      ListeningHabit.night => Icons.nights_stay_rounded,
      null => Icons.schedule_rounded,
    };

    final habitLabel = switch (stat?.dominant) {
      ListeningHabit.morning => strings.tr('Mañana', 'Morning'),
      ListeningHabit.afternoon => strings.tr('Tarde', 'Afternoon'),
      ListeningHabit.night => strings.tr('Noche', 'Night'),
      null => strings.tr('Sin datos', 'No data'),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _HighlightBadge(
                  icon: icon,
                  background: colorScheme.secondaryContainer,
                  foreground: colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.tr(
                          'Horario musical habitual',
                          'Usual listening time',
                        ),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        habitLabel,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (stat != null)
                        Text(
                          strings.tr(
                            'Franja principal: ${stat.dominant.timeRange}',
                            'Peak window: ${stat.dominant.timeRange}',
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (stat != null) ...[
              const SizedBox(height: 12),
              Text(
                strings.tr(
                  'Mañana ${stat.morningPercent} % · Tarde ${stat.afternoonPercent} % · Noche ${stat.nightPercent} %',
                  'Morning ${stat.morningPercent}% · Afternoon ${stat.afternoonPercent}% · Night ${stat.nightPercent}%',
                ),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StreakCard extends ConsumerWidget {
  const _StreakCard({required this.maxStreakDays});

  final int maxStreakDays;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            _HighlightBadge(
              icon: Icons.local_fire_department_rounded,
              background: colorScheme.tertiaryContainer,
              foreground: colorScheme.onTertiaryContainer,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.tr('Racha máxima (Streak)', 'Longest streak'),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    maxStreakDays == 1
                        ? strings.tr('1 día consecutivo', '1 day in a row')
                        : strings.tr(
                            '$maxStreakDays días consecutivos',
                            '$maxStreakDays days in a row',
                          ),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    strings.tr(
                      'Escuchando música sin interrupción en este periodo.',
                      'Listening to music nonstop during this period.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HighlightBadge extends StatelessWidget {
  const _HighlightBadge({
    required this.icon,
    required this.background,
    required this.foreground,
  });

  final IconData icon;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Icon(icon, size: 26, color: foreground),
    );
  }
}
