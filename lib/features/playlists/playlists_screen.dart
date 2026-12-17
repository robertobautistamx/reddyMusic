import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_provider.dart';
import '../library/models/library_models.dart';
import '../personalization/providers/personalization_provider.dart';
import 'models/playlist_models.dart';
import 'providers/playlists_providers.dart';
import 'screens/playlist_detail_screen.dart';
import 'screens/smart_playlist_detail_screen.dart';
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
        if (embedded)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _createPlaylist(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(strings.tr('Nueva playlist', 'New playlist')),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () => _importM3u8(context, ref),
                    icon: const Icon(Icons.file_open_outlined, size: 18),
                    label: Text(strings.tr('Importar M3U8', 'Import M3U8')),
                  ),
                ],
              ),
            ),
          ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              strings.tr('Playlists inteligentes', 'Smart playlists'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(
            height: 112,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: SmartPlaylistType.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final type = SmartPlaylistType.values[index];
                return _SmartPlaylistChipCard(
                  type: type,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SmartPlaylistDetailScreen(type: type),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),

        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              strings.tr('Tus playlists', 'Your playlists'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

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
                          'Crea tus propias listas para organizar tu música o importa un archivo .m3u8.',
                          'Create your own playlists to organize your music or import an .m3u8 file.',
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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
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

    if (embedded) return body;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.tr('Playlists', 'Playlists')),
        actions: [
          IconButton(
            tooltip: strings.tr(
              'Importar playlist M3U8',
              'Import M3U8 playlist',
            ),
            onPressed: () => _importM3u8(context, ref),
            icon: const Icon(Icons.file_open_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => _createPlaylist(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: Text(strings.tr('Nueva', 'New')),
            ),
          ),
        ],
      ),
      body: body,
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

  Future<void> _importM3u8(BuildContext context, WidgetRef ref) async {
    final strings = ref.read(appStringsProvider);
    final picked = await FilePicker.pickFiles(
      dialogTitle: strings.tr(
        'Importar playlist M3U / M3U8',
        'Import M3U / M3U8 playlist',
      ),
      type: FileType.custom,
      allowedExtensions: const ['m3u', 'm3u8'],
    );
    final path = picked.firstOrNull?.path;
    if (path == null || path.isEmpty) return;

    try {
      final result = await ref.read(playlistsDaoProvider).importM3u8File(path);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              result.unmatched > 0
                  ? strings.tr(
                      'Playlist importada: ${result.matched} canciones vinculadas, ${result.unmatched} no encontradas en tu biblioteca.',
                      'Playlist imported: ${result.matched} songs matched, ${result.unmatched} not found in your library.',
                    )
                  : strings.tr(
                      'Playlist importada: ${result.matched} canciones vinculadas.',
                      'Playlist imported: ${result.matched} songs matched.',
                    ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              strings.tr(
                'No se pudo importar la playlist: $e',
                'Could not import playlist: $e',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _SmartPlaylistChipCard extends ConsumerWidget {
  const _SmartPlaylistChipCard({required this.type, required this.onTap});

  final SmartPlaylistType type;
  final VoidCallback onTap;

  IconData _iconFor(SmartPlaylistType t) => switch (t) {
    SmartPlaylistType.favorites => Icons.favorite_rounded,
    SmartPlaylistType.top50 => Icons.local_fire_department_rounded,
    SmartPlaylistType.recentlyAdded => Icons.new_releases_outlined,
    SmartPlaylistType.playedThisWeek => Icons.calendar_today_rounded,
    SmartPlaylistType.forgotten => Icons.history_toggle_off_rounded,
    SmartPlaylistType.neverPlayed => Icons.explore_outlined,
    SmartPlaylistType.dailyMix => Icons.auto_awesome_rounded,
    SmartPlaylistType.shortTrip => Icons.timer_outlined,
    SmartPlaylistType.addedThisMonth => Icons.calendar_month_rounded,
    SmartPlaylistType.forgottenFavorites => Icons.favorite_border_rounded,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return SizedBox(
      width: 174,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: cs.outlineVariant.withAlpha(75)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_iconFor(type), size: 22, color: cs.primary),
              const Spacer(),
              Text(
                strings.translate(type.title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                strings.translate(type.subtitle),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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
