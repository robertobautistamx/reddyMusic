import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_provider.dart';
import '../library/models/library_models.dart';
import '../personalization/providers/personalization_provider.dart';
import 'models/playlist_models.dart';
import 'providers/playlists_providers.dart';
import 'screens/playlist_detail_screen.dart';
import 'widgets/playlist_cover_mosaic.dart';
import 'widgets/playlist_editor_dialog.dart';

enum _PlaylistMenuAction { edit, duplicate, delete }

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key, this.embedded = false});

  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final playlistsAsync = ref.watch(playlistsSummaryProvider);

    final body = CustomScrollView(
      slivers: [
        playlistsAsync.when(
          loading: () => SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  strings.tr('Cargando playlists...', 'Loading playlists...'),
                ),
              ),
            ),
          ),
          error: (error, _) => SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  strings.tr(
                    'Error al cargar playlists: $error',
                    'Error loading playlists: $error',
                  ),
                ),
              ),
            ),
          ),
          data: (items) {
            if (items.isEmpty) {
              return SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
                  child: Column(
                    children: [
                      Icon(
                        Icons.queue_music_rounded,
                        size: 46,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        strings.tr(
                          'Todavía no tienes playlists personalizadas',
                          'You have no custom playlists yet',
                        ),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.tr(
                          'Crea tus propias listas para organizar tu música.',
                          'Create your own lists to organize your music.',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => _createPlaylist(context, ref),
                        icon: const Icon(Icons.add_rounded),
                        label: Text(
                          strings.tr(
                            'Crear primera playlist',
                            'Create first playlist',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            return SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final summary = items[index];
                  return _PlaylistCard(
                    summary: summary,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PlaylistDetailScreen(
                            playlistId: summary.playlist.id,
                          ),
                        ),
                      );
                    },
                    onEdit: () => _editPlaylist(context, ref, summary),
                    onDuplicate: () =>
                        _duplicatePlaylist(context, ref, summary),
                    onDelete: () => _deletePlaylist(context, ref, summary),
                  );
                },
              ),
            );
          },
        ),
      ],
    );

    final fab = FloatingActionButton.extended(
      onPressed: () => _createPlaylist(context, ref),
      icon: const Icon(Icons.add_rounded),
      label: Text(strings.tr('Nueva', 'New')),
    );

    if (embedded) {
      return Stack(
        children: [
          body,
          Positioned(right: 16, bottom: 16, child: fab),
        ],
      );
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(strings.tr('Playlists', 'Playlists'))),
      body: body,
      floatingActionButton: fab,
    );
  }

  Future<void> _createPlaylist(BuildContext context, WidgetRef ref) async {
    final result = await showPlaylistEditorDialog(context, isEditing: false);
    if (result == null) return;

    await ref
        .read(playlistsDaoProvider)
        .createPlaylist(name: result.name, description: result.description);
  }

  Future<void> _editPlaylist(
    BuildContext context,
    WidgetRef ref,
    PlaylistSummary summary,
  ) async {
    final result = await showPlaylistEditorDialog(
      context,
      initialName: summary.playlist.name,
      initialDescription: summary.playlist.description,
      isEditing: true,
    );
    if (result == null) return;

    await ref
        .read(playlistsDaoProvider)
        .updatePlaylist(
          playlistId: summary.playlist.id,
          name: result.name,
          description: result.description,
        );
  }

  Future<void> _duplicatePlaylist(
    BuildContext context,
    WidgetRef ref,
    PlaylistSummary summary,
  ) async {
    final strings = ref.read(appStringsProvider);
    await ref.read(playlistsDaoProvider).duplicatePlaylist(summary.playlist.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.tr(
              'Playlist “${summary.playlist.name}” duplicada.',
              'Playlist “${summary.playlist.name}” duplicated.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _deletePlaylist(
    BuildContext context,
    WidgetRef ref,
    PlaylistSummary summary,
  ) async {
    final confirmed = await showDeletePlaylistDialog(
      context,
      playlistName: summary.playlist.name,
    );
    if (!confirmed) return;

    await ref.read(playlistsDaoProvider).deletePlaylist(summary.playlist.id);
  }
}

class _PlaylistCard extends ConsumerWidget {
  const _PlaylistCard({
    required this.summary,
    required this.onTap,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
  });

  final PlaylistSummary summary;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final metaParts = <String>[
      summary.trackCount == 1
          ? strings.tr('1 canción', '1 song')
          : strings.tr(
              '${summary.trackCount} canciones',
              '${summary.trackCount} songs',
            ),
      if (summary.totalDurationMs > 0)
        formatDurationMs(summary.totalDurationMs),
    ];

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              PlaylistCoverMosaic(
                customCoverPath: summary.playlist.customCoverPath,
                mosaicCovers: summary.mosaicCovers,
                size: 62,
                borderRadius: 10,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      summary.playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (summary.playlist.description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        summary.playlist.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          metaParts.join(' · '),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        if (summary.missingCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: colorScheme.errorContainer,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              strings.tr(
                                '${summary.missingCount} sin archivo',
                                '${summary.missingCount} missing file',
                              ),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colorScheme.onErrorContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              PopupMenuButton<_PlaylistMenuAction>(
                tooltip: strings.tr('Opciones de playlist', 'Playlist options'),
                onSelected: (action) {
                  switch (action) {
                    case _PlaylistMenuAction.edit:
                      onEdit();
                    case _PlaylistMenuAction.duplicate:
                      onDuplicate();
                    case _PlaylistMenuAction.delete:
                      onDelete();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: _PlaylistMenuAction.edit,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.edit_outlined),
                      title: Text(strings.tr('Editar', 'Edit')),
                    ),
                  ),
                  PopupMenuItem(
                    value: _PlaylistMenuAction.duplicate,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.copy_outlined),
                      title: Text(strings.tr('Duplicar', 'Duplicate')),
                    ),
                  ),
                  PopupMenuItem(
                    value: _PlaylistMenuAction.delete,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.delete_outline_rounded),
                      title: Text(strings.tr('Eliminar', 'Delete')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
