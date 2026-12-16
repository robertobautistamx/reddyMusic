import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../../core/database/app_database.dart';
import '../../core/database/database_provider.dart';
import '../../core/scanner/cover_editor_service.dart';
import '../../features/library/models/library_models.dart';
import 'track_cover.dart';

Future<void> showTrackInfoSheet(BuildContext context, Track track) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _TrackInfoSheet(track: track),
  );
}

class _TrackInfoSheet extends ConsumerStatefulWidget {
  const _TrackInfoSheet({required this.track});

  final Track track;

  @override
  ConsumerState<_TrackInfoSheet> createState() => _TrackInfoSheetState();
}

class _TrackInfoSheetState extends ConsumerState<_TrackInfoSheet> {
  late Track _track;
  bool _updatingCover = false;

  @override
  void initState() {
    super.initState();
    _track = widget.track;
  }

  Future<void> _editCover() async {
    if (_updatingCover) return;
    setState(() => _updatingCover = true);
    try {
      final updated = await CoverEditorService.pickAndApplyTrackCover(
        ref: ref,
        track: _track,
      );
      if (updated != null && mounted) {
        setState(() => _track = updated);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Portada actualizada (formato carátula 600×600).'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('No se pudo actualizar la portada: $error'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _updatingCover = false);
    }
  }

  Future<void> _removeCover() async {
    if (_updatingCover) return;
    setState(() => _updatingCover = true);
    try {
      final updated = await CoverEditorService.clearTrackCover(
        ref: ref,
        track: _track,
      );
      if (mounted) {
        setState(() => _track = updated);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Portada eliminada.'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } finally {
      if (mounted) setState(() => _updatingCover = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final track = _track;
    final hasCover = track.coverPath != null && track.coverPath!.isNotEmpty;

    final ext = p.extension(track.fileName).replaceFirst('.', '').toUpperCase();
    final formatLabel = ext.isEmpty ? 'Desconocido' : ext;
    final bitrateLabel = track.bitrate != null && track.bitrate! > 0
        ? (track.bitrate! > 10000
              ? '${(track.bitrate! / 1000).round()} kbps'
              : '${track.bitrate} kbps')
        : null;
    final sampleRateLabel = track.sampleRate != null && track.sampleRate! > 0
        ? '${(track.sampleRate! / 1000).toStringAsFixed(1)} kHz'
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GestureDetector(
                  onTap: _updatingCover ? null : _editCover,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      TrackCover(
                        coverPath: track.coverPath,
                        size: 68,
                        borderRadius: 10,
                      ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: colorScheme.primary,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: colorScheme.surface,
                              width: 2,
                            ),
                          ),
                          child: _updatingCover
                              ? Padding(
                                  padding: const EdgeInsets.all(4),
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: colorScheme.onPrimary,
                                  ),
                                )
                              : Icon(
                                  Icons.edit_rounded,
                                  size: 13,
                                  color: colorScheme.onPrimary,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${track.artist} · ${track.album}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _updatingCover ? null : _editCover,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(
                    hasCover
                        ? 'Cambiar portada (1:1)'
                        : 'Agregar portada (1:1)',
                  ),
                ),
                if (hasCover)
                  OutlinedButton.icon(
                    onPressed: _updatingCover ? null : _removeCover,
                    icon: const Icon(Icons.hide_image_outlined, size: 18),
                    label: const Text('Quitar portada'),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),

            _InfoRow(label: 'Formato', value: formatLabel),
            if (track.durationMs > 0)
              _InfoRow(
                label: 'Duración',
                value: formatDurationMs(track.durationMs),
              ),
            if (track.fileSize > 0)
              _InfoRow(
                label: 'Tamaño',
                value: formatFileSizeBytes(track.fileSize),
              ),
            if (bitrateLabel != null)
              _InfoRow(label: 'Bitrate', value: bitrateLabel),
            if (sampleRateLabel != null)
              _InfoRow(label: 'Frecuencia', value: sampleRateLabel),
            _InfoRow(label: 'Artista', value: track.artist),
            _InfoRow(label: 'Álbum', value: track.album),
            if (track.genre != null && track.genre!.isNotEmpty)
              _InfoRow(label: 'Género', value: track.genre!),
            if (track.year != null && track.year! > 0)
              _InfoRow(label: 'Año', value: '${track.year}'),
            _InfoRow(label: 'Reproducciones', value: '${track.playCount}'),
            if (track.filePath != null && track.filePath!.isNotEmpty)
              _InfoRow(
                label: 'Ruta del archivo',
                value: track.filePath!,
                selectable: true,
              ),

            const SizedBox(height: 18),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                if (track.filePath != null && track.filePath!.isNotEmpty)
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      final file = File(track.filePath!);
                      if (!await file.exists()) return;
                      await SharePlus.instance.share(
                        ShareParams(
                          files: [XFile(track.filePath!)],
                          text: '${track.title} — ${track.artist}',
                        ),
                      );
                    },
                    icon: const Icon(Icons.audio_file_outlined, size: 18),
                    label: const Text('Compartir canción'),
                  ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final info =
                        'Canción: ${track.title}\nArtista: ${track.artist}\nÁlbum: ${track.album}'
                        '${track.durationMs > 0 ? '\nDuración: ${formatDurationMs(track.durationMs)}' : ''}';
                    await SharePlus.instance.share(ShareParams(text: info));
                  },
                  icon: const Icon(Icons.share_outlined, size: 18),
                  label: const Text('Compartir información'),
                ),
                if (track.filePath != null && track.filePath!.isNotEmpty)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: colorScheme.error,
                    ),
                    onPressed: () => _confirmPhysicalDelete(context, ref),
                    icon: const Icon(Icons.delete_forever_outlined, size: 18),
                    label: const Text('Eliminar del dispositivo'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmPhysicalDelete(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final track = _track;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar archivo del dispositivo'),
        content: Text(
          '¿Seguro que deseas eliminar permanentemente “${track.fileName}” '
          'de tu almacenamiento? Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar archivo'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    try {
      final path = track.filePath;
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (await file.exists()) {
          await file.delete();
        }
      }
      await ref.read(tracksDaoProvider).deleteTrackById(track.id);
      if (!context.mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Archivo “${track.title}” eliminado.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo eliminar el archivo: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.label,
    required this.value,
    this.selectable = false,
  });

  final String label;
  final String value;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: selectable
                ? SelectableText(value, style: theme.textTheme.bodySmall)
                : Text(value, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
  }
}
