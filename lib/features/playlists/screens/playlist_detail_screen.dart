import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../library/models/library_models.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../player/widgets/mini_player.dart';
import '../models/playlist_models.dart';
import '../providers/playlists_providers.dart';
import '../widgets/pick_tracks_sheet.dart';
import '../widgets/playlist_cover_mosaic.dart';
import '../widgets/playlist_editor_dialog.dart';

enum _DetailMenuAction {
  changeCover,
  clearCover,
  duplicate,
  exportM3u8,
  delete,
}

class PlaylistDetailScreen extends ConsumerWidget {
  const PlaylistDetailScreen({super.key, required this.playlistId});

  final String playlistId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final playlistAsync = ref.watch(playlistDetailProvider(playlistId));
    final entriesAsync = ref.watch(playlistEntriesProvider(playlistId));
    final currentTrackId = ref.watch(
      playerStateProvider.select((s) => s.currentTrack?.id),
    );
    final isPlaying = ref.watch(playerStateProvider.select((s) => s.isPlaying));

    final playlist = playlistAsync.asData?.value;

    return Scaffold(
      appBar: AppBar(
        title: Text(playlist?.name ?? strings.tr('Playlist', 'Playlist')),
        actions: [
          if (playlist != null) ...[
            IconButton(
              tooltip: strings.tr('Editar playlist', 'Edit playlist'),
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _editPlaylist(context, ref, playlist),
            ),
            PopupMenuButton<_DetailMenuAction>(
              tooltip: strings.tr('Más opciones', 'More options'),
              onSelected: (action) =>
                  _handleAction(context, ref, playlist, action),
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: _DetailMenuAction.changeCover,
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.image_outlined),
                    title: Text(strings.tr('Cambiar portada', 'Change cover')),
                  ),
                ),
                if (playlist.customCoverPath != null &&
                    playlist.customCoverPath!.isNotEmpty)
                  PopupMenuItem(
                    value: _DetailMenuAction.clearCover,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.grid_view_outlined),
                      title: Text(
                        strings.tr(
                          'Usar mosaico automático',
                          'Use automatic mosaic',
                        ),
                      ),
                    ),
                  ),
                PopupMenuItem(
                  value: _DetailMenuAction.duplicate,
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.copy_outlined),
                    title: Text(
                      strings.tr('Duplicar playlist', 'Duplicate playlist'),
                    ),
                  ),
                ),
                PopupMenuItem(
                  value: _DetailMenuAction.exportM3u8,
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.download_outlined),
                    title: Text(strings.tr('Exportar M3U8', 'Export M3U8')),
                  ),
                ),
                PopupMenuItem(
                  value: _DetailMenuAction.delete,
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.delete_outline_rounded),
                    title: Text(
                      strings.tr('Eliminar playlist', 'Delete playlist'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      bottomNavigationBar: const MiniPlayer(),
      body: entriesAsync.when(
        loading: () => Center(
          child: Text(strings.tr('Cargando canciones...', 'Loading songs...')),
        ),
        error: (e, _) => Center(
          child: Text(
            strings.tr(
              'Error al cargar playlist: $e',
              'Error loading playlist: $e',
            ),
          ),
        ),
        data: (entries) {
          final playableTracks = [
            for (final e in entries)
              if (!e.isFileMissing) e.track,
          ];
          final missingCount = entries.length - playableTracks.length;
          final totalDurationMs = entries.fold<int>(
            0,
            (sum, e) => sum + e.track.durationMs,
          );
          final mosaicCovers = <String>{
            for (final e in entries)
              if (e.track.coverPath != null && e.track.coverPath!.isNotEmpty)
                e.track.coverPath!,
          }.take(4).toList();

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        GestureDetector(
                          onTap: playlist == null
                              ? null
                              : () => _pickCustomCover(context, ref, playlist),
                          child: PlaylistCoverMosaic(
                            customCoverPath: playlist?.customCoverPath,
                            mosaicCovers: mosaicCovers,
                            size: 92,
                            borderRadius: 12,
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                playlist?.name ??
                                    strings.tr('Playlist', 'Playlist'),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              if (playlist != null &&
                                  playlist.description.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  playlist.description,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 6),
                              Text(
                                '${entries.length == 1 ? strings.tr('1 canción', '1 song') : strings.tr('${entries.length} canciones', '${entries.length} songs')}'
                                '${totalDurationMs > 0 ? ' · ${formatDurationMs(totalDurationMs)}' : ''}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (missingCount > 0) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: colorScheme.errorContainer.withAlpha(160),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 18,
                              color: colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                missingCount == 1
                                    ? strings.tr(
                                        '1 canción no tiene archivo local (se conserva en la playlist sin eliminarse).',
                                        '1 song has no local file (kept in the playlist without deleting).',
                                      )
                                    : strings.tr(
                                        '$missingCount canciones no tienen archivo local (se conservan en la playlist sin eliminarse).',
                                        '$missingCount songs have no local file (kept in the playlist without deleting).',
                                      ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          onPressed: playableTracks.isEmpty
                              ? null
                              : () => ref
                                    .read(audioHandlerProvider)
                                    .playQueue(playableTracks),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: Text(strings.tr('Reproducir', 'Play')),
                        ),
                        OutlinedButton.icon(
                          onPressed: playlist == null
                              ? null
                              : () => showPickTracksForPlaylistSheet(
                                  context,
                                  playlistId: playlist.id,
                                  playlistName: playlist.name,
                                ),
                          icon: const Icon(Icons.add_rounded),
                          label: Text(
                            strings.tr('Agregar canciones', 'Add songs'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.music_note_outlined,
                                size: 44,
                                color: colorScheme.onSurfaceVariant,
                              ),
                              const SizedBox(height: 10),
                              Text(
                                strings.tr(
                                  'Esta playlist está vacía',
                                  'This playlist is empty',
                                ),
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                strings.tr(
                                  'Toca "Agregar canciones" o usa el menú de cualquier canción en tu Biblioteca.',
                                  'Tap "Add songs" or use the menu on any song in your Library.',
                                ),
                                textAlign: TextAlign.center,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ReorderableListView.builder(
                        buildDefaultDragHandles: false,
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: entries.length,
                        onReorderItem: (oldIndex, newIndex) {
                          ref
                              .read(playlistsDaoProvider)
                              .reorderEntries(
                                playlistId: playlistId,
                                oldIndex: oldIndex,
                                newIndex: newIndex,
                              );
                        },
                        itemBuilder: (context, index) {
                          final entry = entries[index];
                          final isMissing = entry.isFileMissing;
                          final isCurrent =
                              !isMissing && currentTrackId == entry.track.id;

                          return _PlaylistEntryTile(
                            key: ValueKey('pl_entry_${entry.entryId}'),
                            index: index,
                            entry: entry,
                            isCurrent: isCurrent,
                            isPlaying: isPlaying,
                            onTap: () {
                              if (isMissing) {
                                ScaffoldMessenger.of(context)
                                  ..hideCurrentSnackBar()
                                  ..showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        strings.tr(
                                          'Archivo no encontrado en este dispositivo. Re-escanea tu carpeta o revincúlalo desde Ajustes/Backup.',
                                          'File not found on this device. Rescan your folder or relink it from Settings/Backup.',
                                        ),
                                      ),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                return;
                              }

                              final playableIndex = playableTracks.indexWhere(
                                (t) => t.id == entry.track.id,
                              );
                              ref
                                  .read(audioHandlerProvider)
                                  .playQueue(
                                    playableTracks,
                                    initialIndex: playableIndex >= 0
                                        ? playableIndex
                                        : 0,
                                  );
                            },
                            onRemove: () => ref
                                .read(playlistsDaoProvider)
                                .removeEntryFromPlaylist(
                                  playlistId: playlistId,
                                  entryId: entry.entryId,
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

  Future<void> _handleAction(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
    _DetailMenuAction action,
  ) async {
    final strings = ref.read(appStringsProvider);
    switch (action) {
      case _DetailMenuAction.changeCover:
        await _pickCustomCover(context, ref, playlist);
      case _DetailMenuAction.clearCover:
        await ref
            .read(playlistsDaoProvider)
            .updateCustomCover(playlistId: playlist.id, coverPath: null);
      case _DetailMenuAction.duplicate:
        await ref.read(playlistsDaoProvider).duplicatePlaylist(playlist.id);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                strings.tr(
                  'Playlist duplicada correctamente.',
                  'Playlist duplicated successfully.',
                ),
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      case _DetailMenuAction.exportM3u8:
        await _exportM3u8(context, ref, playlist);
      case _DetailMenuAction.delete:
        await _deletePlaylist(context, ref, playlist);
    }
  }

  Future<void> _pickCustomCover(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final strings = ref.read(appStringsProvider);
    final picked = await FilePicker.pickFiles(
      dialogTitle: strings.tr(
        'Elegir portada de playlist',
        'Choose playlist cover',
      ),
      type: FileType.image,
    );
    final path = picked.firstOrNull?.path;
    if (path == null || path.isEmpty) return;

    await ref
        .read(playlistsDaoProvider)
        .updateCustomCover(playlistId: playlist.id, coverPath: path);
  }

  Future<void> _exportM3u8(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final strings = ref.read(appStringsProvider);
    final content = await ref
        .read(playlistsDaoProvider)
        .buildM3u8Content(playlist.id);
    final safeName = playlist.name.replaceAll(RegExp(r'[^\w\- ]'), '_');
    final savedUri = await FilePicker.saveFile(
      dialogTitle: strings.tr('Exportar playlist M3U8', 'Export M3U8 playlist'),
      fileName: '$safeName.m3u8',
      bytes: Uint8List.fromList(utf8.encode(content)),
      mimeType: 'audio/x-mpegurl',
    );
    if (savedUri == null) return;

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.tr(
              'Playlist exportada en formato M3U8.',
              'Playlist exported in M3U8 format.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _editPlaylist(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final result = await showPlaylistEditorDialog(
      context,
      initialName: playlist.name,
      initialDescription: playlist.description,
      isEditing: true,
    );
    if (result == null) return;

    await ref
        .read(playlistsDaoProvider)
        .updatePlaylist(
          playlistId: playlist.id,
          name: result.name,
          description: result.description,
        );
  }

  Future<void> _deletePlaylist(
    BuildContext context,
    WidgetRef ref,
    Playlist playlist,
  ) async {
    final confirmed = await showDeletePlaylistDialog(
      context,
      playlistName: playlist.name,
    );
    if (!confirmed) return;

    await ref.read(playlistsDaoProvider).deletePlaylist(playlist.id);
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }
}

class _PlaylistEntryTile extends ConsumerWidget {
  const _PlaylistEntryTile({
    super.key,
    required this.index,
    required this.entry,
    required this.isCurrent,
    required this.isPlaying,
    required this.onTap,
    required this.onRemove,
  });

  final int index;
  final PlaylistTrackEntry entry;
  final bool isCurrent;
  final bool isPlaying;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMissing = entry.isFileMissing;

    return Material(
      color: isCurrent
          ? colorScheme.primaryContainer.withAlpha(70)
          : Colors.transparent,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        leading: isMissing
            ? Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colorScheme.errorContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.link_off_rounded,
                  color: colorScheme.onErrorContainer,
                ),
              )
            : TrackCover(
                coverPath: entry.track.coverPath,
                size: 46,
                borderRadius: 10,
              ),
        title: Text(
          entry.track.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodyLarge?.copyWith(
            fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
            color: isMissing
                ? colorScheme.onSurfaceVariant
                : (isCurrent ? colorScheme.primary : null),
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${entry.track.artist} · ${entry.track.album}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (isMissing)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    strings.tr('Archivo no encontrado', 'File not found'),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: colorScheme.onErrorContainer,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCurrent)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Icon(
                  isPlaying
                      ? Icons.graphic_eq_rounded
                      : Icons.pause_circle_outline_rounded,
                  size: 18,
                  color: colorScheme.primary,
                ),
              ),
            IconButton(
              tooltip: strings.tr(
                'Quitar de la playlist',
                'Remove from playlist',
              ),
              icon: const Icon(Icons.remove_circle_outline_rounded, size: 20),
              onPressed: onRemove,
            ),
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.all(6),
                child: Icon(Icons.drag_handle_rounded),
              ),
            ),
          ],
        ),
        onTap: onTap,
      ),
    );
  }
}
