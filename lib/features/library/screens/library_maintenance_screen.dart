import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/scanner/cover_editor_service.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../../shared/widgets/track_info_sheet.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../providers/library_providers.dart';
import '../services/library_maintenance_service.dart';

class LibraryMaintenanceScreen extends ConsumerStatefulWidget {
  const LibraryMaintenanceScreen({super.key});

  @override
  ConsumerState<LibraryMaintenanceScreen> createState() =>
      _LibraryMaintenanceScreenState();
}

class _LibraryMaintenanceScreenState
    extends ConsumerState<LibraryMaintenanceScreen> {
  LibraryMaintenanceReport? _report;
  bool _loading = true;
  bool _cleaning = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _runAudit());
  }

  Future<void> _runAudit() async {
    if (!mounted) return;
    setState(() => _loading = true);
    try {
      final tracks =
          ref.read(allActiveTracksProvider).asData?.value ?? const <Track>[];
      final report = await LibraryMaintenanceService.analyzeLibrary(tracks);
      if (mounted) {
        setState(() {
          _report = report;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _cleanCache() async {
    final report = _report;
    if (report == null || _cleaning || report.orphanCacheFiles.isEmpty) return;

    setState(() => _cleaning = true);
    try {
      final result = await LibraryMaintenanceService.cleanOrphanCoverCache(
        report.orphanCacheFiles,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Limpieza completada: ${result.deletedCount} archivos eliminados (${LibraryMaintenanceService.formatBytes(result.freedBytes)} liberados).',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      await _runAudit();
    } finally {
      if (mounted) setState(() => _cleaning = false);
    }
  }

  Future<void> _pickCover(Track track) async {
    try {
      final updated = await CoverEditorService.pickAndApplyTrackCover(
        ref: ref,
        track: track,
      );
      if (updated != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Portada guardada para ${track.title}.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        await _runAudit();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo actualizar la portada: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final m = ref.watch(appStringsProvider).maintenance;
    final report = _report;

    return Scaffold(
      appBar: AppBar(
        title: Text(m.title),
        actions: [
          IconButton(
            tooltip: m.refreshTooltip,
            onPressed: _loading ? null : _runAudit,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading || report == null
          ? const Center(child: CircularProgressIndicator())
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _SummaryMetricCard(
                            icon: Icons.copy_all_rounded,
                            label: m.duplicatesLabel,
                            value: '${report.duplicateExtraTracksCount}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SummaryMetricCard(
                            icon: Icons.image_not_supported_outlined,
                            label: m.noCoverLabel,
                            value: '${report.tracksWithoutCover.length}',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _SummaryMetricCard(
                            icon: Icons.cleaning_services_rounded,
                            label: m.freeCacheLabel,
                            value: LibraryMaintenanceService.formatBytes(
                              report.totalOrphanBytes,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.cleaning_services_rounded,
                                  color: cs.primary,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Caché de portadas huérfanas',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              report.orphanCacheFiles.isEmpty
                                  ? 'Tu caché de portadas está limpia. No hay imágenes sin uso.'
                                  : 'Se encontraron ${report.orphanCacheFiles.length} imágenes en caché sin ninguna canción asociada (${LibraryMaintenanceService.formatBytes(report.totalOrphanBytes)} recuperables).',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            if (report.orphanCacheFiles.isNotEmpty) ...[
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                onPressed: _cleaning ? null : _cleanCache,
                                icon: const Icon(
                                  Icons.delete_sweep_rounded,
                                  size: 18,
                                ),
                                label: Text(
                                  _cleaning
                                      ? 'Limpiando...'
                                      : 'Liberar ${LibraryMaintenanceService.formatBytes(report.totalOrphanBytes)}',
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    _SectionHeading(
                      icon: Icons.image_not_supported_outlined,
                      title:
                          'Canciones sin portada (${report.tracksWithoutCover.length})',
                    ),
                    const SizedBox(height: 8),
                    if (report.tracksWithoutCover.isEmpty)
                      const _EmptySectionCard(
                        message: 'Todas las canciones activas tienen carátula asignada.',
                      )
                    else
                      Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (final entry
                                in report.tracksWithoutCover
                                    .take(25)
                                    .indexed) ...[
                              if (entry.$1 > 0)
                                Divider(
                                  height: 1,
                                  indent: 70,
                                  endIndent: 16,
                                  color: cs.outlineVariant.withAlpha(80),
                                ),
                              ListTile(
                                leading: TrackCover(
                                  coverPath: entry.$2.coverPath,
                                  size: 44,
                                  borderRadius: 8,
                                ),
                                title: Text(
                                  entry.$2.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: Text(
                                  '${entry.$2.artist} · ${entry.$2.album}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                trailing: FilledButton.tonal(
                                  onPressed: () => _pickCover(entry.$2),
                                  child: const Text('Portada'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    const SizedBox(height: 18),
                    _SectionHeading(
                      icon: Icons.copy_all_rounded,
                      title:
                          'Posibles duplicadas (${report.duplicateGroups.length} grupos)',
                    ),
                    const SizedBox(height: 8),
                    if (report.duplicateGroups.isEmpty)
                      const _EmptySectionCard(
                        message: 'No se detectaron canciones duplicadas en tu biblioteca.',
                      )
                    else
                      for (final group in report.duplicateGroups.take(20))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            margin: EdgeInsets.zero,
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    14,
                                    12,
                                    14,
                                    6,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          group.keyLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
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
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          group.byHash
                                              ? 'Idénticas'
                                              : 'Similar',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                                color: cs.primary,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                for (final track in group.tracks)
                                  ListTile(
                                    dense: true,
                                    leading: TrackCover(
                                      coverPath: track.coverPath,
                                      size: 40,
                                      borderRadius: 8,
                                    ),
                                    title: Text(
                                      track.fileName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    subtitle: Text(
                                      track.filePath ?? 'Sin ruta',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    trailing: IconButton(
                                      tooltip: 'Ver información o eliminar',
                                      icon: const Icon(
                                        Icons.info_outline_rounded,
                                      ),
                                      onPressed: () async {
                                        await showTrackInfoSheet(
                                          context,
                                          track,
                                        );
                                        if (mounted) await _runAudit();
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _SummaryMetricCard extends StatelessWidget {
  const _SummaryMetricCard({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: cs.primary),
            const SizedBox(height: 6),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.icon, required this.title});

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySectionCard extends StatelessWidget {
  const _EmptySectionCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
