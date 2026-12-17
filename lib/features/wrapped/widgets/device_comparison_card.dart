import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../personalization/providers/personalization_provider.dart';
import '../models/wrapped_models.dart';

class DeviceComparisonCard extends ConsumerWidget {
  const DeviceComparisonCard({super.key, required this.deviceSplit});

  final DeviceSplitStat deviceSplit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final pcRatio = (deviceSplit.pcPercent / 100.0).clamp(0.0, 1.0);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.devices_rounded,
                  size: 20,
                  color: colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  strings.tr(
                    'Comparativa de dispositivos',
                    'Device comparison',
                  ),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              strings.translate(deviceSplit.summaryHeadline),
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),

            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0, end: pcRatio),
              duration: const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, animatedPcRatio, _) {
                final pcFlex = (animatedPcRatio * 1000).round();
                final mobileFlex = ((1.0 - animatedPcRatio) * 1000).round();

                return ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: SizedBox(
                    height: 14,
                    child: Row(
                      children: [
                        if (pcFlex > 0)
                          Expanded(
                            flex: pcFlex,
                            child: Container(color: colorScheme.primary),
                          ),
                        if (mobileFlex > 0)
                          Expanded(
                            flex: mobileFlex,
                            child: Container(color: colorScheme.tertiary),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),

            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                _DeviceLegendItem(
                  color: colorScheme.primary,
                  icon: Icons.computer_rounded,
                  label:
                      'PC: ${deviceSplit.pcPercent} % (${formatListeningTime(deviceSplit.pcDurationMs)})',
                ),
                _DeviceLegendItem(
                  color: colorScheme.tertiary,
                  icon: Icons.smartphone_rounded,
                  label:
                      '${strings.tr('Celular', 'Mobile')}: ${deviceSplit.mobilePercent} % (${formatListeningTime(deviceSplit.mobileDurationMs)})',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _DeviceLegendItem extends StatelessWidget {
  const _DeviceLegendItem({
    required this.color,
    required this.icon,
    required this.label,
  });

  final Color color;
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Icon(
          icon,
          size: 16,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
