import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/app_database.dart';
import '../../../core/platform/storage_permission_service.dart';
import '../../../core/scanner/scanner_models.dart';
import '../../../core/scanner/scanner_provider.dart';
import '../../personalization/providers/personalization_provider.dart';

class MusicFoldersCard extends ConsumerWidget {
  const MusicFoldersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);

    final foldersAsync = ref.watch(musicFoldersStreamProvider);
    final activeCount = ref.watch(activeTrackCountProvider).asData?.value ?? 0;
    final missingCount =
        ref.watch(missingTrackCountProvider).asData?.value ?? 0;
    final scanProgress = ref.watch(scannerControllerProvider);
    final permissionStatus =
        ref.watch(audioPermissionProvider).asData?.value ??
        StoragePermissionStatus.granted;
    final supportsAndroidAutoDiscovery = ref
        .watch(androidMediaStoreBridgeProvider)
        .isSupported;

    final folders = foldersAsync.asData?.value ?? const <MusicFolder>[];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.tr('Carpetas de música', 'Music folders'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.tr(
                          'Formatos: MP3, FLAC, M4A/AAC, OGG, WAV y Opus.',
                          'Formats: MP3, FLAC, M4A/AAC, OGG, WAV, and Opus.',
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
            const SizedBox(height: 14),

            if (permissionStatus != StoragePermissionStatus.granted) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: colorScheme.tertiaryContainer.withAlpha(170),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.folder_special_rounded,
                          size: 20,
                          color: colorScheme.onTertiaryContainer,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            strings.tr(
                              'Permiso de música local requerido',
                              'Local music permission required',
                            ),
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colorScheme.onTertiaryContainer,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      permissionStatus ==
                              StoragePermissionStatus.permanentlyDenied
                          ? strings.tr(
                              'Habilita el acceso a "Música y audio" en los ajustes de Android para poder leer tus carpetas.',
                              'Enable access to "Music and audio" in Android settings to read your folders.',
                            )
                          : strings.tr(
                              'Para buscar y reproducir tu música offline, Android necesita que aceptes el permiso de lectura de audio.',
                              'To find and play your offline music, Android needs you to grant audio reading permission.',
                            ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onTertiaryContainer,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (permissionStatus ==
                            StoragePermissionStatus.permanentlyDenied)
                          FilledButton.icon(
                            onPressed: () async {
                              await ref
                                  .read(audioPermissionProvider.notifier)
                                  .openSystemSettings();
                            },
                            icon: const Icon(Icons.settings_outlined, size: 18),
                            label: Text(
                              strings.tr(
                                'Abrir ajustes de Android',
                                'Open Android settings',
                              ),
                            ),
                          )
                        else
                          FilledButton.icon(
                            onPressed: () => ref
                                .read(scannerControllerProvider.notifier)
                                .requestStoragePermission(),
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: Text(
                              strings.tr(
                                'Permitir acceso a música',
                                'Allow music access',
                              ),
                            ),
                          ),
                        TextButton(
                          onPressed: () => ref
                              .read(audioPermissionProvider.notifier)
                              .refresh(),
                          child: Text(
                            strings.tr('Ya lo activé', 'I already enabled it'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatPill(
                  icon: Icons.music_note_rounded,
                  label: strings.tr(
                    '$activeCount ${activeCount == 1 ? 'canción' : 'canciones'}',
                    '$activeCount ${activeCount == 1 ? 'song' : 'songs'}',
                  ),
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                ),
                if (missingCount > 0)
                  _StatPill(
                    icon: Icons.warning_amber_rounded,
                    label: strings.tr(
                      '$missingCount ${missingCount == 1 ? 'no encontrada' : 'no encontradas'}',
                      '$missingCount missing',
                    ),
                    backgroundColor: colorScheme.errorContainer,
                    foregroundColor: colorScheme.onErrorContainer,
                  ),
              ],
            ),
            const SizedBox(height: 16),

            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (supportsAndroidAutoDiscovery)
                  FilledButton.icon(
                    onPressed: scanProgress.isScanning
                        ? null
                        : () => ref
                              .read(scannerControllerProvider.notifier)
                              .discoverAndScanAndroidMusic(),
                    icon: const Icon(Icons.manage_search_rounded, size: 18),
                    label: Text(
                      strings.tr(
                        'Buscar música en el celular',
                        'Find music on phone',
                      ),
                    ),
                  ),
                if (supportsAndroidAutoDiscovery)
                  OutlinedButton.icon(
                    onPressed: scanProgress.isScanning
                        ? null
                        : () => ref
                              .read(scannerControllerProvider.notifier)
                              .pickAndAddFolder(),
                    icon: const Icon(
                      Icons.create_new_folder_outlined,
                      size: 18,
                    ),
                    label: Text(strings.tr('Agregar carpeta', 'Add folder')),
                  )
                else
                  FilledButton.icon(
                    onPressed: scanProgress.isScanning
                        ? null
                        : () => ref
                              .read(scannerControllerProvider.notifier)
                              .pickAndAddFolder(),
                    icon: const Icon(
                      Icons.create_new_folder_outlined,
                      size: 18,
                    ),
                    label: Text(strings.tr('Agregar carpeta', 'Add folder')),
                  ),
                OutlinedButton.icon(
                  onPressed: scanProgress.isScanning || folders.isEmpty
                      ? null
                      : () => ref
                            .read(scannerControllerProvider.notifier)
                            .scanLibrary(),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(strings.tr('Re-escanear', 'Rescan')),
                ),
                if (folders.isNotEmpty)
                  TextButton.icon(
                    onPressed: scanProgress.isScanning
                        ? null
                        : () => ref
                              .read(scannerControllerProvider.notifier)
                              .scanLibrary(forceFullRescan: true),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: Text(
                      strings.tr('Re-escaneo completo', 'Full rescan'),
                    ),
                  ),
              ],
            ),

            if (scanProgress.phase != ScanPhase.idle) ...[
              const SizedBox(height: 16),
              _ScanStatusBanner(
                progress: scanProgress,
                onOpenAppSettings: () => ref
                    .read(audioPermissionProvider.notifier)
                    .openSystemSettings(),
              ),
            ],

            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 8),

            foldersAsync.when(
              loading: () => Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  strings.tr('Cargando carpetas...', 'Loading folders...'),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  strings.tr(
                    'Error al cargar carpetas: $error',
                    'Error loading folders: $error',
                  ),
                  style: TextStyle(color: colorScheme.error),
                ),
              ),
              data: (items) {
                if (items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Row(
                      children: [
                        Icon(
                          Icons.folder_off_outlined,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            strings.tr(
                              'Todavía no has agregado carpetas. Toca "Agregar carpeta" '
                                  'para indexar tu música local.',
                              'You have not added any folders yet. Tap "Add folder" '
                                  'to scan your local music.',
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return Column(
                  children: [
                    for (var i = 0; i < items.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      _FolderTile(
                        folder: items[i],
                        enabled: !scanProgress.isScanning,
                        onRemove: () => ref
                            .read(scannerControllerProvider.notifier)
                            .removeFolder(items[i].id),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _FolderTile extends ConsumerWidget {
  const _FolderTile({
    required this.folder,
    required this.enabled,
    required this.onRemove,
  });

  final MusicFolder folder;
  final bool enabled;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final folderName = p.basename(folder.path);
    final scannedLabel = folder.lastScannedAt != null
        ? strings.tr(
            'Último escaneo: ${_formatDateTime(folder.lastScannedAt!)}',
            'Last scan: ${_formatDateTime(folder.lastScannedAt!)}',
          )
        : strings.tr('Pendiente de escanear', 'Pending scan');

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Icon(Icons.folder_rounded, color: colorScheme.primary),
      title: Text(
        folderName.isEmpty ? folder.path : folderName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            folder.path,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            scannedLabel,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      trailing: IconButton(
        tooltip: strings.tr('Quitar carpeta', 'Remove folder'),
        onPressed: enabled ? onRemove : null,
        icon: const Icon(Icons.delete_outline_rounded),
      ),
    );
  }

  static String _formatDateTime(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(dt.day)}/${two(dt.month)}/${dt.year} ${two(dt.hour)}:${two(dt.minute)}';
  }
}

class _ScanStatusBanner extends ConsumerWidget {
  const _ScanStatusBanner({
    required this.progress,
    required this.onOpenAppSettings,
  });

  final ScanProgress progress;
  final VoidCallback onOpenAppSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);

    if (progress.phase == ScanPhase.error) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorScheme.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.error_outline, color: colorScheme.onErrorContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    progress.permissionDenied
                        ? (progress.errorMessage ??
                              strings.tr(
                                'Permiso requerido.',
                                'Permission required.',
                              ))
                        : strings.tr(
                            'Error al escanear: ${progress.errorMessage ?? 'Error desconocido'}',
                            'Scan error: ${progress.errorMessage ?? 'Unknown error'}',
                          ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
            if (progress.permissionPermanentlyDenied) ...[
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: onOpenAppSettings,
                icon: const Icon(Icons.settings_outlined, size: 18),
                label: Text(
                  strings.tr(
                    'Abrir ajustes de Android',
                    'Open Android settings',
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    }

    if (progress.phase == ScanPhase.completed) {
      final summaryParts = <String>[
        if (progress.addedCount > 0)
          strings.tr(
            '${progress.addedCount} nuevas',
            '${progress.addedCount} new',
          ),
        if (progress.updatedCount > 0)
          strings.tr(
            '${progress.updatedCount} actualizadas',
            '${progress.updatedCount} updated',
          ),
        if (progress.relinkedCount > 0)
          strings.tr(
            '${progress.relinkedCount} revinculadas',
            '${progress.relinkedCount} relinked',
          ),
        if (progress.missingCount > 0)
          strings.tr(
            '${progress.missingCount} no encontradas',
            '${progress.missingCount} missing',
          ),
      ];
      final summaryText = summaryParts.isEmpty
          ? strings.tr(
              'Biblioteca al día (${progress.totalFiles} archivos revisados).',
              'Library up to date (${progress.totalFiles} files checked).',
            )
          : strings.tr(
              'Escaneo completado: ${summaryParts.join(' · ')}.',
              'Scan completed: ${summaryParts.join(' · ')}.',
            );

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: colorScheme.secondaryContainer.withAlpha(140),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              color: colorScheme.primary,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                summaryText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSecondaryContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    final title = switch (progress.phase) {
      ScanPhase.discovering => strings.tr(
        'Buscando archivos de audio...',
        'Searching for audio files...',
      ),
      ScanPhase.scanning => strings.tr(
        'Escaneando ${progress.processedFiles} de ${progress.totalFiles} archivos...',
        'Scanning ${progress.processedFiles} of ${progress.totalFiles} files...',
      ),
      ScanPhase.saving => strings.tr(
        'Guardando canciones en tu biblioteca...',
        'Saving songs to your library...',
      ),
      _ => strings.tr('Escaneando...', 'Scanning...'),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withAlpha(130),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (progress.progressFraction != null)
                Text(
                  '${(progress.progressFraction! * 100).round()} %',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(value: progress.progressFraction),
          ),
          if (progress.currentFileName != null) ...[
            const SizedBox(height: 6),
            Text(
              progress.currentFileName!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: foregroundColor),
          const SizedBox(width: 6),
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium
                ?.copyWith(color: foregroundColor, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
