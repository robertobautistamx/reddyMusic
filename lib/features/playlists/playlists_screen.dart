import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_provider.dart';
import '../library/models/library_models.dart';
import 'models/playlist_models.dart';
import 'providers/playlists_providers.dart';
import 'screens/playlist_detail_screen.dart';
import 'screens/smart_playlist_detail_screen.dart';
import 'widgets/playlist_cover_mosaic.dart';
import 'widgets/playlist_editor_dialog.dart';

enum _PlaylistMenuAction { edit, duplicate, delete }

/// Pantalla principal de Playlists personalizadas + 7 Playlists Inteligentes locales.
class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key, this.embedded = false});

  /// Cuando es true, se renderiza dentro de una pestaña de Biblioteca sin AppBar propio.
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final playlistsAsync = ref.watch(playlistsSummaryProvider);

    final body = CustomScrollView(
      slivers: [
        // --- Acciones rápidas cuando está embebida ---
        if (embedded)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(
                children: [
                  FilledButton.tonalIcon(
                    onPressed: () => _createPlaylist(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Nueva playlist'),
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () => _importM3u8(context, ref),
                    icon: const Icon(Icons.file_open_outlined, size: 18),
                    label: const Text('Importar M3U8'),
                  ),
                ],
              ),
            ),
          ),

        // --- Sección de Playlists Inteligentes (100 % locales) ---
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              'Playlists inteligentes',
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

        // --- Encabezado de playlists personalizadas ---
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 8),
            child: Text(
              'Tus playlists',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),

        // --- Lista de playlists personalizadas ---
        playlistsAsync.when(
          loading: () => const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Cargando playlists...')),
            ),
          ),
          error: (error, _) => SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(child: Text('Error al cargar playlists: $error')),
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
                        'Todavía no tienes playlists personalizadas',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Crea tus propias listas para organizar tu música o importa un archivo .m3u8.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => _createPlaylist(context, ref),
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Crear primera playlist'),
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
        title: const Text('Playlists'),
        actions: [
          IconButton(
            tooltip: 'Importar playlist M3U8',
            onPressed: () => _importM3u8(context, ref),
            icon: const Icon(Icons.file_open_outlined),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.tonalIcon(
              onPressed: () => _createPlaylist(context, ref),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Nueva'),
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
    await ref.read(playlistsDaoProvider).duplicatePlaylist(summary.playlist.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Playlist “${summary.playlist.name}” duplicada.'),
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
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Importar playlist M3U / M3U8',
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
              'Playlist importada: ${result.matched} canciones vinculadas'
              '${result.unmatched > 0 ? ', ${result.unmatched} no encontradas en tu biblioteca.' : '.'}',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('No se pudo importar la playlist: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
}

class _SmartPlaylistChipCard extends StatelessWidget {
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
  };

  @override
  Widget build(BuildContext context) {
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
                type.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                type.subtitle,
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

class _PlaylistCard extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    final metaParts = <String>[
      '${summary.trackCount} ${summary.trackCount == 1 ? 'canción' : 'canciones'}',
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
                              '${summary.missingCount} sin archivo',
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
                tooltip: 'Opciones de playlist',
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
                itemBuilder: (_) => const [
                  PopupMenuItem(
                    value: _PlaylistMenuAction.edit,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Editar'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _PlaylistMenuAction.duplicate,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.copy_outlined),
                      title: Text('Duplicar'),
                    ),
                  ),
                  PopupMenuItem(
                    value: _PlaylistMenuAction.delete,
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline_rounded),
                      title: Text('Eliminar'),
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
