import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../providers/playlists_providers.dart';
import 'playlist_editor_dialog.dart';

Future<void> showAddToPlaylistSheet(
  BuildContext context, {
  required Track track,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) =>
        SizedBox(height: 460, child: _AddToPlaylistSheet(track: track)),
  );
}

class _AddToPlaylistSheet extends ConsumerWidget {
  const _AddToPlaylistSheet({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final playlistsAsync = ref.watch(playlistsSummaryProvider);
    final isFavorite = ref
        .watch(trackFavoriteStatusProvider(track.id))
        .maybeWhen(data: (v) => v, orElse: () => track.isFavorite);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.tr('Guardar en...', 'Save to...'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _createAndAdd(context, ref),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: Text(strings.tr('Nueva', 'New')),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        ListTile(
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: colorScheme.primary,
            ),
          ),
          title: Text(
            strings.tr('Tus me gusta', 'Liked songs'),
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            isFavorite
                ? strings.tr('En tus favoritos', 'In your favorites')
                : strings.tr(
                    'Agregar a tus favoritos',
                    'Add to your favorites',
                  ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: Icon(
            isFavorite
                ? Icons.check_circle_rounded
                : Icons.add_circle_outline_rounded,
            color: isFavorite
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          ),
          onTap: () => toggleTrackFavorite(
            ref,
            track.copyWith(isFavorite: isFavorite),
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: playlistsAsync.when(
            loading: () => Center(
              child: Text(
                strings.tr('Cargando playlists...', 'Loading playlists...'),
              ),
            ),
            error: (e, _) =>
                Center(child: Text('${strings.tr('Error', 'Error')}: $e')),
            data: (items) {
              if (items.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.queue_music_rounded,
                          size: 42,
                          color: colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          strings.tr(
                            'Aún no tienes playlists',
                            'You have no playlists yet',
                          ),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          strings.tr(
                            'Crea tu primera playlist con el botón "Nueva".',
                            'Create your first playlist with the "New" button.',
                          ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final summary = items[index];
                  return ListTile(
                    leading: TrackCover(
                      coverPath: summary.coverPath,
                      size: 44,
                      borderRadius: 10,
                    ),
                    title: Text(
                      summary.playlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      summary.trackCount == 1
                          ? strings.tr('1 canción', '1 song')
                          : strings.tr(
                              '${summary.trackCount} canciones',
                              '${summary.trackCount} songs',
                            ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    onTap: () async {
                      await ref.read(playlistsDaoProvider).addTracksToPlaylist(
                        summary.playlist.id,
                        [track.id],
                      );
                      if (!context.mounted) return;
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context)
                        ..hideCurrentSnackBar()
                        ..showSnackBar(
                          SnackBar(
                            content: Text(
                              strings.tr(
                                'Agregada a “${summary.playlist.name}”.',
                                'Added to “${summary.playlist.name}”.',
                              ),
                            ),
                            behavior: SnackBarBehavior.floating,
                            duration: const Duration(seconds: 2),
                          ),
                        );
                    },
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Future<void> _createAndAdd(BuildContext context, WidgetRef ref) async {
    final strings = ref.read(appStringsProvider);
    final form = await showPlaylistEditorDialog(context, isEditing: false);
    if (form == null) return;

    final dao = ref.read(playlistsDaoProvider);
    final playlistId = await dao.createPlaylist(
      name: form.name,
      description: form.description,
    );
    await dao.addTracksToPlaylist(playlistId, [track.id]);

    if (!context.mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            strings.tr(
              'Creada “${form.name}” y canción agregada.',
              'Created “${form.name}” and added song.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }
}
