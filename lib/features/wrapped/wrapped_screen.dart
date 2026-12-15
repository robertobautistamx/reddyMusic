import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/audio/player_provider.dart';
import '../../core/database/database_provider.dart';
import '../../shared/widgets/track_cover.dart';
import 'models/wrapped_models.dart';
import 'providers/wrapped_providers.dart';

/// Pantalla de Estadísticas Musicales Locales / Wrapped.
///
/// Incluye:
/// - 6 filtros: Hoy, Últimos 7 días, Últimos 30 días, Este mes, Este año y Todo.
/// - Top 10 canciones, Top 10 artistas, Top 5 álbumes y Top 5 géneros.
/// - Gráfico de horarios de escucha (24 horas) y racha máxima de días consecutivos.
/// - Historial reciente de reproducciones.
/// - Exportar/compartir tarjeta de resumen como imagen PNG (`RepaintBoundary`).
/// - Activar/desactivar registro de estadísticas y borrar historial con confirmación.
class WrappedScreen extends ConsumerStatefulWidget {
  const WrappedScreen({super.key});

  @override
  ConsumerState<WrappedScreen> createState() => _WrappedScreenState();
}

class _WrappedScreenState extends ConsumerState<WrappedScreen> {
  final GlobalKey _shareCardKey = GlobalKey();
  bool _exportingImage = false;
  bool _trackingEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadTrackingPref();
  }

  Future<void> _loadTrackingPref() async {
    final raw = await ref
        .read(settingsDaoProvider)
        .getValue('stats_tracking_enabled');
    if (mounted) {
      setState(() => _trackingEnabled = raw != 'false');
    }
  }

  Future<void> _toggleTracking(bool enabled) async {
    setState(() => _trackingEnabled = enabled);
    await ref.read(audioHandlerProvider).setStatsTrackingEnabled(enabled);
  }

  Future<void> _confirmClearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar historial musical'),
        content: const Text(
          'Se eliminarán todas las estadísticas locales y contadores de reproducción. Tus archivos de música y playlists no se verán afectados.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Borrar historial'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(playbackEventsDaoProvider).clearAllHistory();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Historial musical borrado.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _shareSummaryImage() async {
    if (_exportingImage) return;
    setState(() => _exportingImage = true);
    try {
      final boundary =
          _shareCardKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final dir = await getTemporaryDirectory();
      final outFile = File(
        p.join(
          dir.path,
          'reddy_music_stats_${DateTime.now().millisecondsSinceEpoch}.png',
        ),
      );
      await outFile.writeAsBytes(byteData.buffer.asUint8List());
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(outFile.path)],
          text: 'Mi resumen musical local en Reddy Music',
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo compartir la imagen: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exportingImage = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final filter = ref.watch(wrappedFilterProvider);
    final yearsAsync = ref.watch(wrappedAvailableYearsProvider);
    final reportAsync = ref.watch(wrappedReportProvider);
    final years = yearsAsync.asData?.value ?? [DateTime.now().year];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Estadísticas'),
        actions: [
          if (reportAsync.asData?.value.isEmpty == false)
            IconButton(
              tooltip: 'Compartir resumen como imagen',
              icon: _exportingImage
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.share_outlined),
              onPressed: _exportingImage ? null : _shareSummaryImage,
            ),
          PopupMenuButton<String>(
            tooltip: 'Opciones de estadísticas',
            onSelected: (v) {
              if (v == 'toggle') _toggleTracking(!_trackingEnabled);
              if (v == 'clear') _confirmClearHistory();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'toggle',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    _trackingEnabled
                        ? Icons.pause_circle_outline
                        : Icons.play_circle_outline,
                  ),
                  title: Text(
                    _trackingEnabled
                        ? 'Pausar registro de estadísticas'
                        : 'Activar registro de estadísticas',
                  ),
                ),
              ),
              const PopupMenuItem(
                value: 'clear',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline_rounded),
                  title: Text('Borrar historial'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // --- Filtros de periodo (6 opciones) ---
          SizedBox(
            height: 46,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: WrappedPeriodType.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final type = WrappedPeriodType.values[index];
                return ChoiceChip(
                  label: Text(type.label),
                  selected: filter.periodType == type,
                  onSelected: (_) => ref
                      .read(wrappedFilterProvider.notifier)
                      .setPeriodType(type),
                );
              },
            ),
          ),
          if (filter.periodType == WrappedPeriodType.selectedYear &&
              years.length > 1)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
              child: Row(
                children: [
                  const Text('Año: '),
                  DropdownButton<int>(
                    value: years.contains(filter.selectedYear)
                        ? filter.selectedYear
                        : years.first,
                    items: [
                      for (final y in years)
                        DropdownMenuItem(value: y, child: Text('$y')),
                    ],
                    onChanged: (y) {
                      if (y != null) {
                        ref
                            .read(wrappedFilterProvider.notifier)
                            .setSelectedYear(y);
                      }
                    },
                  ),
                ],
              ),
            ),
          if (!_trackingEnabled)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 4),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'El registro de estadísticas está desactivado actualmente.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          Expanded(
            child: reportAsync.when(
              loading: () =>
                  const Center(child: Text('Calculando estadísticas...')),
              error: (e, _) => Center(child: Text('Error: $e')),
              data: (report) {
                if (report.isEmpty) {
                  return Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.insights_rounded,
                              size: 52,
                              color: cs.onSurfaceVariant,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'Sin estadísticas en este periodo',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Escucha tus canciones locales durante al menos 30 segundos y aquí verás tu tiempo, rachas, horarios y Top 10.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 32),
                  children: [
                    // --- Tarjeta resumen compartible como imagen PNG ---
                    RepaintBoundary(
                      key: _shareCardKey,
                      child: _ShareableSummaryCard(report: report),
                    ),
                    const SizedBox(height: 14),

                    // --- Métricas clave ---
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        _MiniMetricTile(
                          icon: Icons.local_fire_department_rounded,
                          label: 'Racha máxima',
                          value: '${report.maxStreakDays} días',
                        ),
                        if (report.habit != null)
                          _MiniMetricTile(
                            icon: Icons.schedule_rounded,
                            label: 'Horario habitual',
                            value: report.habit!.dominant.label,
                          ),
                        if (report.peakMonth != null)
                          _MiniMetricTile(
                            icon: Icons.calendar_month_rounded,
                            label: 'Mes pico',
                            value: report.peakMonth!.monthLabel,
                          ),
                        _MiniMetricTile(
                          icon: Icons.devices_rounded,
                          label: 'Dispositivos',
                          value: report.deviceSplit.summaryHeadline,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // --- Gráfico de horarios de reproducción (24 h) ---
                    if (report.hourlyPlayCounts.length == 24) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Horarios de reproducción',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                height: 110,
                                width: double.infinity,
                                child: CustomPaint(
                                  painter: _HourlyChartPainter(
                                    counts: report.hourlyPlayCounts,
                                    barColor: cs.primary,
                                    labelColor: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],

                    // --- Top 10 Canciones ---
                    if (report.topTracks.isNotEmpty) ...[
                      _RankingCard(
                        title: 'Top ${report.topTracks.length} canciones',
                        items: report.topTracks,
                      ),
                      const SizedBox(height: 14),
                    ],

                    // --- Top 10 Artistas ---
                    if (report.topArtists.isNotEmpty) ...[
                      _RankingCard(
                        title: 'Top ${report.topArtists.length} artistas',
                        items: report.topArtists,
                      ),
                      const SizedBox(height: 14),
                    ],

                    // --- Top Álbumes ---
                    if (report.topAlbums.isNotEmpty) ...[
                      _RankingCard(
                        title: 'Álbumes más escuchados',
                        items: report.topAlbums,
                      ),
                      const SizedBox(height: 14),
                    ],

                    // --- Top Géneros ---
                    if (report.topGenres.isNotEmpty) ...[
                      _RankingCard(
                        title: 'Géneros frecuentes',
                        items: report.topGenres,
                      ),
                      const SizedBox(height: 14),
                    ],

                    // --- Historial musical reciente ---
                    if (report.recentHistory.isNotEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Historial reciente',
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              for (final row in report.recentHistory.take(15))
                                ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: TrackCover(
                                    coverPath: row.track.coverPath,
                                    size: 40,
                                    borderRadius: 6,
                                  ),
                                  title: Text(
                                    row.track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  subtitle: Text(
                                    '${row.track.artist} · ${formatListeningTime(row.event.durationPlayedMs)}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ShareableSummaryCard extends StatelessWidget {
  const _ShareableSummaryCard({required this.report});
  final WrappedReport report;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final topTrack = report.topTracks.firstOrNull;
    final topArtist = report.topArtists.firstOrNull;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            cs.primary.withAlpha(220),
            Color.lerp(cs.primary, Colors.black, 0.72)!,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.graphic_eq_rounded,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              Text(
                'REDDY MUSIC · ${report.filter.periodType.label.toUpperCase()}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            formatListeningTime(report.totalDurationMs),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
            ),
          ),
          Text(
            '${report.totalEvents} reproducciones · ${report.uniqueTracksCount} canciones · ${report.uniqueArtistsCount} artistas',
            style: const TextStyle(color: Colors.white70, fontSize: 13),
          ),
          if (topTrack != null || topArtist != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(65),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (topTrack != null)
                    Text(
                      'Canción #1: ${topTrack.title} (${topTrack.playCount}x)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (topArtist != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Artista #1: ${topArtist.title} (${formatListeningTime(topArtist.totalDurationMs)})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniMetricTile extends StatelessWidget {
  const _MiniMetricTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: 168,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withAlpha(75)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 19, color: cs.primary),
          const SizedBox(height: 6),
          Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelSmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(
              context,
            ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class _RankingCard extends StatelessWidget {
  const _RankingCard({required this.title, required this.items});

  final String title;
  final List<WrappedRankedItem> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final maxMs = items.first.totalDurationMs.clamp(1, 1 << 30);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (var i = 0; i < items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        SizedBox(
                          width: 24,
                          child: Text(
                            '#${i + 1}',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: cs.primary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (items[i].coverPath != null) ...[
                          TrackCover(
                            coverPath: items[i].coverPath,
                            size: 36,
                            borderRadius: 6,
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                items[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (items[i].subtitle != null)
                                Text(
                                  items[i].subtitle!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${items[i].playCount}x · ${formatListeningTime(items[i].totalDurationMs)}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (items[i].totalDurationMs / maxMs).clamp(
                          0.05,
                          1.0,
                        ),
                        minHeight: 4,
                        backgroundColor: cs.surfaceContainerHigh,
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

class _HourlyChartPainter extends CustomPainter {
  const _HourlyChartPainter({
    required this.counts,
    required this.barColor,
    required this.labelColor,
  });

  final List<int> counts;
  final Color barColor;
  final Color labelColor;

  @override
  void paint(Canvas canvas, Size size) {
    final maxVal = counts.fold<int>(1, (a, b) => a > b ? a : b);
    final chartHeight = size.height - 20;
    final step = size.width / 24;
    final barW = (step - 3).clamp(2.0, 14.0);
    final paint = Paint()..color = barColor;

    for (var h = 0; h < 24; h++) {
      final frac = counts[h] / maxVal;
      final barH = (chartHeight * frac).clamp(2.0, chartHeight);
      final left = h * step + (step - barW) / 2;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, chartHeight - barH, barW, barH),
          const Radius.circular(3),
        ),
        paint..color = barColor.withValues(alpha: 0.35 + 0.65 * frac),
      );
      if (h % 6 == 0) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${h}h',
            style: TextStyle(color: labelColor, fontSize: 10),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(left, chartHeight + 4));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _HourlyChartPainter oldDelegate) =>
      oldDelegate.counts != counts || oldDelegate.barColor != barColor;
}
