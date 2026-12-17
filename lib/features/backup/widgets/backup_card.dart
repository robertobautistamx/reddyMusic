import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/scanner/scanner_provider.dart';
import '../../../core/theme/theme_provider.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../models/backup_models.dart';
import '../providers/backup_providers.dart';
import '../screens/relink_tracks_screen.dart';
import '../services/backup_service.dart';

class BackupCard extends ConsumerStatefulWidget {
  const BackupCard({super.key});

  @override
  ConsumerState<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends ConsumerState<BackupCard> {
  bool _isBusy = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final missingCount =
        ref.watch(missingTrackCountProvider).asData?.value ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.tr(
                'Backup portable (PC ↔ Celular)',
                'Portable backup (PC ↔ Mobile)',
              ),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              strings.tr(
                'Exporta un .zip ligero (sin copiar MP3/FLAC) con tus playlists, '
                    'favoritos, ajustes e historial de Reddy Pulse. Al importar puedes '
                    'Reemplazar o Fusionar sin duplicar estadísticas.',
                'Export a lightweight .zip (without copying MP3/FLAC) with your playlists, '
                    'favorites, settings, and Reddy Pulse history. When importing you can '
                    'Replace or Merge without duplicating stats.',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: _isBusy ? null : _exportBackup,
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: Text(strings.tr('Exportar .zip', 'Export .zip')),
                ),
                OutlinedButton.icon(
                  onPressed: _isBusy ? null : _importBackup,
                  icon: const Icon(Icons.download_rounded, size: 18),
                  label: Text(strings.tr('Importar .zip', 'Import .zip')),
                ),
                if (missingCount > 0)
                  FilledButton.tonalIcon(
                    onPressed: _isBusy ? null : _openRelinkScreen,
                    icon: const Icon(Icons.link_rounded, size: 18),
                    label: Text(
                      strings.tr(
                        'Revincular pendientes ($missingCount)',
                        'Relink pending ($missingCount)',
                      ),
                    ),
                  ),
              ],
            ),
            if (_isBusy) ...[
              const SizedBox(height: 14),
              const LinearProgressIndicator(),
            ],
          ],
        ),
      ),
    );
  }

  void _openRelinkScreen() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const RelinkTracksScreen()));
  }

  Future<void> _exportBackup() async {
    final strings = ref.read(appStringsProvider);
    setState(() => _isBusy = true);
    try {
      final service = ref.read(backupServiceProvider);
      final result = await service.buildBackupZip();

      final savedUri = await FilePicker.saveFile(
        dialogTitle: strings.tr(
          'Guardar backup portable de Reddy Music',
          'Save Reddy Music portable backup',
        ),
        fileName: result.suggestedFileName,
        bytes: result.zipBytes,
        mimeType: 'application/zip',
      );

      if (!mounted) return;
      if (savedUri == null) return;

      final sizeKb = (result.zipBytes.length / 1024).toStringAsFixed(1);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              strings.tr(
                'Backup exportado ($sizeKb KB): ${result.tracksCount} pistas, '
                    '${result.playlistsCount} playlists y ${result.eventsCount} escuchas.',
                'Backup exported ($sizeKb KB): ${result.tracksCount} tracks, '
                    '${result.playlistsCount} playlists, and ${result.eventsCount} plays.',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              strings.tr(
                'Error al exportar backup: $error',
                'Error exporting backup: $error',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _importBackup() async {
    final strings = ref.read(appStringsProvider);
    final mode = await _askImportMode();
    if (mode == null || !mounted) return;

    final picked = await FilePicker.pickFile(
      dialogTitle: strings.tr(
        'Seleccionar archivo de backup (.zip)',
        'Select backup file (.zip)',
      ),
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    if (picked == null || !mounted) return;

    setState(() => _isBusy = true);
    try {
      final path = picked.path;
      if (path != null &&
          path.isNotEmpty &&
          await File(path).length() > BackupService.maxZipBytes) {
        throw FormatException(
          strings.tr(
            'El archivo supera el tamaño máximo permitido (50 MB).',
            'The file exceeds the maximum allowed size (50 MB).',
          ),
        );
      }
      final bytes = await picked.readAsBytes();

      final summary = await ref
          .read(backupServiceProvider)
          .importBackupZip(bytes, mode: mode);

      if (mode == BackupImportMode.replace) {
        ref.invalidate(themeModeProvider);
      }

      if (!mounted) return;
      await _showImportSummaryDialog(summary);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              strings.tr(
                'Error al importar backup: $error',
                'Error importing backup: $error',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<BackupImportMode?> _askImportMode() {
    final strings = ref.read(appStringsProvider);
    return showDialog<BackupImportMode>(
      context: context,
      builder: (context) {
        final theme = Theme.of(context);
        final colorScheme = theme.colorScheme;
        return AlertDialog(
          title: Text(
            strings.tr(
              '¿Cómo deseas importar el backup?',
              'How would you like to import the backup?',
            ),
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ImportModeOption(
                  icon: Icons.merge_type_rounded,
                  title: strings.translate(BackupImportMode.merge.title),
                  badge: strings.tr('Recomendado', 'Recommended'),
                  description: strings.translate(
                    BackupImportMode.merge.description,
                  ),
                  accentColor: colorScheme.primary,
                  onTap: () =>
                      Navigator.of(context).pop(BackupImportMode.merge),
                ),
                const SizedBox(height: 10),
                _ImportModeOption(
                  icon: Icons.restart_alt_rounded,
                  title: strings.translate(BackupImportMode.replace.title),
                  description: strings.translate(
                    BackupImportMode.replace.description,
                  ),
                  accentColor: colorScheme.error,
                  onTap: () =>
                      Navigator.of(context).pop(BackupImportMode.replace),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(strings.tr('Cancelar', 'Cancel')),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showImportSummaryDialog(BackupImportSummary summary) {
    final strings = ref.read(appStringsProvider);
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          strings.tr(
            'Importación completada (${strings.translate(summary.mode.title)})',
            'Import completed (${strings.translate(summary.mode.title)})',
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SummaryRow(
              icon: Icons.link_rounded,
              label: strings.tr(
                'Pistas revinculadas automáticamente',
                'Tracks relinked automatically',
              ),
              value: '${summary.relinkedCount}',
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              icon: Icons.link_off_rounded,
              label: strings.tr(
                'Pistas pendientes de revincular',
                'Tracks pending relink',
              ),
              value: '${summary.pendingRelinkCount}',
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              icon: Icons.queue_music_rounded,
              label: strings.tr('Playlists importadas', 'Playlists imported'),
              value: '${summary.playlistsImportedCount}',
            ),
            const SizedBox(height: 8),
            _SummaryRow(
              icon: Icons.insights_rounded,
              label: strings.tr(
                'Escuchas de Reddy Pulse agregadas',
                'Reddy Pulse plays added',
              ),
              value: '${summary.eventsImportedCount}',
            ),
            if (summary.eventsSkippedDuplicateCount > 0) ...[
              const SizedBox(height: 6),
              Text(
                strings.tr(
                  'Se omitieron ${summary.eventsSkippedDuplicateCount} escuchas duplicadas automáticamente.',
                  '${summary.eventsSkippedDuplicateCount} duplicate plays were skipped automatically.',
                ),
                style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                  color: Theme.of(dialogContext).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(strings.tr('Cerrar', 'Close')),
          ),
          if (summary.pendingRelinkCount > 0)
            FilledButton.icon(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                _openRelinkScreen();
              },
              icon: const Icon(Icons.link_rounded, size: 18),
              label: Text(strings.tr('Revincular ahora', 'Relink now')),
            ),
        ],
      ),
    );
  }
}

class _ImportModeOption extends StatelessWidget {
  const _ImportModeOption({
    required this.icon,
    required this.title,
    required this.description,
    required this.accentColor,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String description;
  final Color accentColor;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: accentColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: accentColor.withAlpha(32),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badge!,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: accentColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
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
    return Row(
      children: [
        Icon(icon, size: 18, color: theme.colorScheme.primary),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
        Text(
          value,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
