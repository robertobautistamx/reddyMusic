import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../core/database/app_database.dart';
import '../../../core/platform/storage_permission_service.dart';
import '../../../core/scanner/scanner_models.dart';
import '../../../core/scanner/scanner_provider.dart';

/// Tarjeta modular dentro de Ajustes para gestionar las carpetas locales de
/// música, lanzar escaneos en segundo plano y ver el progreso en tiempo real.
class MusicFoldersCard extends ConsumerWidget {
  const MusicFoldersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
            // --- Encabezado y contadores en tiempo real ---
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Carpetas de música',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Formatos: MP3, FLAC, M4A/AAC, OGG, WAV y Opus.',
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

            // Banner de permiso de música local (visible en Android cuando aún no se concede).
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
                            'Permiso de música local requerido',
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
                          ? 'Habilita el acceso a "Música y audio" en los ajustes de Android para poder leer tus carpetas.'
                          : 'Para buscar y reproducir tu música offline, Android necesita que aceptes el permiso de lectura de audio.',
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
                            label: const Text('Abrir ajustes de Android'),
                          )
                        else
                          FilledButton.icon(
                            onPressed: () => ref
                                .read(scannerControllerProvider.notifier)
                                .requestStoragePermission(),
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Permitir acceso a música'),
                          ),
                        TextButton(
                          onPressed: () => ref
                              .read(audioPermissionProvider.notifier)
                              .refresh(),
                          child: const Text('Ya lo activé'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],

            // Chips de resumen de biblioteca
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatPill(
                  icon: Icons.music_note_rounded,
                  label:
                      '$activeCount ${activeCount == 1 ? 'canción' : 'canciones'}',
                  backgroundColor: colorScheme.primaryContainer,
                  foregroundColor: colorScheme.onPrimaryContainer,
                ),
                if (missingCount > 0)
                  _StatPill(
                    icon: Icons.warning_amber_rounded,
                    label:
                        '$missingCount ${missingCount == 1 ? 'no encontrada' : 'no encontradas'}',
                    backgroundColor: colorScheme.errorContainer,
                    foregroundColor: colorScheme.onErrorContainer,
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // Botones de acción (Wrap evita desbordes en pantallas angostas)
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
                    label: const Text('Buscar música en el celular'),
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
                    label: const Text('Agregar carpeta'),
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
                    label: const Text('Agregar carpeta'),
                  ),
                OutlinedButton.icon(
                  onPressed: scanProgress.isScanning || folders.isEmpty
                      ? null
                      : () => ref
                            .read(scannerControllerProvider.notifier)
                            .scanLibrary(),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Re-escanear'),
                ),
                if (folders.isNotEmpty)
                  TextButton.icon(
                    onPressed: scanProgress.isScanning
                        ? null
                        : () => ref
                              .read(scannerControllerProvider.notifier)
                              .scanLibrary(forceFullRescan: true),
                    icon: const Icon(Icons.sync_rounded, size: 18),
                    label: const Text('Re-escaneo completo'),
                  ),
              ],
            ),

            // --- Indicador de progreso o resumen del último escaneo ---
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

            // --- Lista de carpetas configuradas ---
            foldersAsync.when(
              loading: () => Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text(
                  'Cargando carpetas...',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              error: (error, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Error al cargar carpetas: $error',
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
                            'Todavía no has agregado carpetas. Toca "Agregar carpeta" '
                            'para indexar tu música local.',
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

class _FolderTile extends StatelessWidget {
  const _FolderTile({
    required this.folder,
    required this.enabled,
    required this.onRemove,
  });

  final MusicFolder folder;
  final bool enabled;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final folderName = p.basename(folder.path);
    final scannedLabel = folder.lastScannedAt != null
        ? 'Último escaneo: ${_formatDateTime(folder.lastScannedAt!)}'
        : 'Pendiente de escanear';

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
        tooltip: 'Quitar carpeta',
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

class _ScanStatusBanner extends StatelessWidget {
  const _ScanStatusBanner({
    required this.progress,
    required this.onOpenAppSettings,
  });

  final ScanProgress progress;
  final VoidCallback onOpenAppSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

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
                        ? (progress.errorMessage ?? 'Permiso requerido.')
                        : 'Error al escanear: ${progress.errorMessage ?? 'Error desconocido'}',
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
                label: const Text('Abrir ajustes de Android'),
              ),
            ],
          ],
        ),
      );
    }

    if (progress.phase == ScanPhase.completed) {
      final summaryParts = <String>[
        if (progress.addedCount > 0) '${progress.addedCount} nuevas',
        if (progress.updatedCount > 0) '${progress.updatedCount} actualizadas',
        if (progress.relinkedCount > 0)
          '${progress.relinkedCount} revinculadas',
        if (progress.missingCount > 0)
          '${progress.missingCount} no encontradas',
      ];
      final summaryText = summaryParts.isEmpty
          ? 'Biblioteca al día (${progress.totalFiles} archivos revisados).'
          : 'Escaneo completado: ${summaryParts.join(' · ')}.';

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

    // Fases activas: discovering, scanning o saving.
    final title = switch (progress.phase) {
      ScanPhase.discovering => 'Buscando archivos de audio...',
      ScanPhase.scanning =>
        'Escaneando ${progress.processedFiles} de ${progress.totalFiles} archivos...',
      ScanPhase.saving => 'Guardando canciones en SQLite...',
      _ => 'Escaneando...',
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
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: foregroundColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
