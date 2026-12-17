import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/scanner/scanner_provider.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../player/widgets/mini_player.dart';
import '../providers/backup_providers.dart';

class RelinkTracksScreen extends ConsumerWidget {
  const RelinkTracksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final missingAsync = ref.watch(missingTracksStreamProvider);
    final scanProgress = ref.watch(scannerControllerProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.tr('Revincular canciones', 'Relink songs')),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: scanProgress.isScanning
                  ? null
                  : () async {
                      await ref
                          .read(scannerControllerProvider.notifier)
                          .scanLibrary();
                      if (!context.mounted) return;
                      final s = ref.read(appStringsProvider);
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              s.tr(
                                'Re-escaneo completado. Las coincidencias por huella digital se vincularon automáticamente.',
                                'Rescan completed. Fingerprint matches were linked automatically.',
                              ),
                            ),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                    },
              icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
              label: Text(strings.tr('Auto-vincular', 'Auto-link')),
            ),
          ),
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
      body: missingAsync.when(
        loading: () => Center(
          child: Text(
            strings.tr(
              'Cargando pistas pendientes...',
              'Loading pending tracks...',
            ),
          ),
        ),
        error: (error, _) => Center(child: Text('Error: $error')),
        data: (tracks) {
          if (tracks.isEmpty) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 56,
                        color: colorScheme.primary,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        strings.tr(
                          '¡Todas tus canciones están vinculadas!',
                          'All your songs are linked!',
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.tr(
                          'No hay archivos pendientes por localizar en este dispositivo.',
                          'There are no pending files to locate on this device.',
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: colorScheme.secondaryContainer.withAlpha(130),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    strings.tr(
                      'Hay ${tracks.length} ${tracks.length == 1 ? 'canción pendiente' : 'canciones pendientes'}. '
                          'Puedes elegir el archivo de audio local de cada una o usar "Auto-vincular" tras copiar tus carpetas.',
                      'There ${tracks.length == 1 ? 'is 1 pending song' : 'are ${tracks.length} pending songs'}. '
                          'You can choose the local audio file for each one or use "Auto-link" after copying your folders.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSecondaryContainer,
                    ),
                  ),
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.only(bottom: 24),
                  itemCount: tracks.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final track = tracks[index];
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.link_off_rounded,
                          color: colorScheme.onErrorContainer,
                        ),
                      ),
                      title: Text(
                        track.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${track.artist} · ${track.album}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            strings.tr(
                              'Archivo original: ${track.fileName}',
                              'Original file: ${track.fileName}',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      trailing: FilledButton.tonalIcon(
                        onPressed: () => _pickAndRelink(context, ref, track),
                        icon: const Icon(Icons.link_rounded, size: 18),
                        label: Text(strings.tr('Vincular', 'Link')),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _pickAndRelink(
    BuildContext context,
    WidgetRef ref,
    Track track,
  ) async {
    final s = ref.read(appStringsProvider);
    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: s.tr(
          'Selecciona el archivo local para “${track.title}”',
          'Select the local file for “${track.title}”',
        ),
        type: FileType.custom,
        allowedExtensions: const [
          'mp3',
          'flac',
          'm4a',
          'aac',
          'ogg',
          'wav',
          'opus',
        ],
      );
      if (picked == null || picked.path == null) return;

      await ref
          .read(backupServiceProvider)
          .relinkTrackManually(
            missingTrackId: track.id,
            localFilePath: picked.path!,
          );

      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              s.tr(
                '“${track.title}” revinculada correctamente.',
                '“${track.title}” relinked successfully.',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              s.tr('No se pudo revincular: $error', 'Could not relink: $error'),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }
}
