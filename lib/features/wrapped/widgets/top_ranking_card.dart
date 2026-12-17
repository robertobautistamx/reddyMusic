import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/track_cover.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../models/wrapped_models.dart';

class TopRankingCard extends ConsumerWidget {
  const TopRankingCard({
    super.key,
    required this.title,
    required this.icon,
    required this.items,
    this.showCover = true,
  });

  final String title;
  final IconData icon;
  final List<WrappedRankedItem> items;
  final bool showCover;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final maxDurationMs = items.isEmpty
        ? 1
        : items.first.totalDurationMs.clamp(1, 1 << 30);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 20, color: colorScheme.primary),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              Text(
                strings.tr(
                  'Aún no hay suficientes escuchas en este periodo.',
                  'Not enough plays in this period yet.',
                ),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              )
            else
              Column(
                children: [
                  for (var i = 0; i < items.length; i++) ...[
                    if (i > 0) const SizedBox(height: 12),
                    _RankingRow(
                      rank: i + 1,
                      item: items[i],
                      ratio: (items[i].totalDurationMs / maxDurationMs).clamp(
                        0.08,
                        1.0,
                      ),
                      showCover: showCover,
                    ),
                  ],
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _RankingRow extends StatelessWidget {
  const _RankingRow({
    required this.rank,
    required this.item,
    required this.ratio,
    required this.showCover,
  });

  final int rank;
  final WrappedRankedItem item;
  final double ratio;
  final bool showCover;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isFirst = rank == 1;

    return Row(
      children: [
        SizedBox(
          width: 26,
          child: Text(
            '#$rank',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              color: isFirst
                  ? colorScheme.primary
                  : colorScheme.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (showCover) ...[
          TrackCover(
            coverPath: item.coverPath,
            size: 40,
            borderRadius: 8,
            iconSize: 20,
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${formatListeningTime(item.totalDurationMs)} · ${item.playCount}x',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              if (item.subtitle != null && item.subtitle!.isNotEmpty) ...[
                Text(
                  item.subtitle!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const SizedBox(height: 5),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: ratio),
                duration: Duration(milliseconds: 420 + rank * 70),
                curve: Curves.easeOutCubic,
                builder: (context, animatedRatio, _) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: animatedRatio,
                      minHeight: 6,
                      backgroundColor: colorScheme.surfaceContainerHighest,
                      color: isFirst
                          ? colorScheme.primary
                          : colorScheme.primary.withAlpha(165),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}
