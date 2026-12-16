import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/scanner/cover_editor_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../../shared/widgets/track_info_sheet.dart';
import '../../playlists/widgets/add_to_playlist_sheet.dart';
import '../models/library_models.dart';

enum _TrackMenuAction {
  playNow,
  playNext,
  addToEnd,
  addToPlaylist,
  editCover,
  info,
}

class TrackListTile extends ConsumerWidget {
  const TrackListTile({
    super.key,
    required this.track,
    this.queueContext,
    this.indexInQueue,
    this.showTrackNumber = false,
    this.showAlbumInSubtitle = true,
    this.showTitle = true,
    this.showArtist = true,
    this.showDuration = true,
    this.showFavoriteBadge = true,
    this.coverSize = 48,
    this.coverRadius = 8,
    this.compactDensity = false,
    this.extendedSubtitle = false,
    this.onTap,
  });

  final Track track;
  final List<Track>? queueContext;
  final int? indexInQueue;
  final bool showTrackNumber;
  final bool showAlbumInSubtitle;
  final bool showTitle;
  final bool showArtist;
  final bool showDuration;
  final bool showFavoriteBadge;
  final double coverSize;
  final double coverRadius;
  final bool compactDensity;
  final bool extendedSubtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = ReddyColorTokens.of(context);
    final isCurrentTrack = ref.watch(
      playerStateProvider.select((s) => s.currentTrack?.id == track.id),
    );
    final isPlaying = ref.watch(
      playerStateProvider.select(
        (s) => showTrackNumber && s.currentTrack?.id == track.id && s.isPlaying,
      ),
    );

    final subtitleParts = <String>[
      if (showArtist) track.artist,
      if (showAlbumInSubtitle && track.album.isNotEmpty) track.album,
      if (extendedSubtitle &&
          track.genre != null &&
          track.genre!.isNotEmpty &&
          track.genre != 'Sin género')
        track.genre!,
      if (extendedSubtitle && track.bitrate != null && track.bitrate! > 0)
        '${(track.bitrate! / 1000).round()} kbps',
    ];
    final subtitle = subtitleParts.join(' · ');

    return ListTile(
      dense: compactDensity,
      visualDensity: compactDensity
          ? VisualDensity.compact
          : VisualDensity.standard,
      contentPadding: EdgeInsets.fromLTRB(
        16,
        compactDensity ? 0 : 2,
        8,
        compactDensity ? 0 : 2,
      ),
      selected: isCurrentTrack,
      selectedTileColor: tokens.selectedColor,
      leading: showTrackNumber
          ? SizedBox(
              width: 36,
              child: Center(
                child: isCurrentTrack
                    ? Icon(
                        isPlaying
                            ? Icons.graphic_eq_rounded
                            : Icons.pause_rounded,
                        size: 18,
                        color: colorScheme.primary,
                      )
                    : Text(
                        track.trackNumber != null
                            ? '${track.trackNumber}'
                            : '•',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            )
          : TrackCover(
              coverPath: track.coverPath,
              size: compactDensity
                  ? (coverSize * 0.82).clamp(36, 52)
                  : coverSize,
              borderRadius: coverRadius,
            ),
      title: showTitle
          ? Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: isCurrentTrack ? FontWeight.w700 : FontWeight.w600,
                color: isCurrentTrack ? colorScheme.primary : null,
              ),
            )
          : null,
      subtitle: subtitle.isNotEmpty
          ? Text(
              subtitle,
              maxLines: extendedSubtitle ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            )
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDuration && track.durationMs > 0)
            Padding(
              padding: const EdgeInsets.only(right: 2),
              child: Text(
                formatDurationMs(track.durationMs),
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          if (showFavoriteBadge)
            IconButton(
              tooltip: track.isFavorite
                  ? 'Quitar de favoritos'
                  : 'Agregar a favoritos',
              onPressed: () => toggleTrackFavorite(ref, track),
              icon: Icon(
                track.isFavorite
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                color: track.isFavorite
                    ? tokens.favoriteColor
                    : colorScheme.onSurfaceVariant,
                size: 20,
              ),
            ),
          PopupMenuButton<_TrackMenuAction>(
            tooltip: 'Más opciones',
            icon: const Icon(Icons.more_vert_rounded, size: 20),
            onSelected: (action) => _handleMenuAction(context, ref, action),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: _TrackMenuAction.playNow,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.play_arrow_rounded),
                  title: Text('Reproducir ahora'),
                ),
              ),
              PopupMenuItem(
                value: _TrackMenuAction.playNext,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.playlist_play_rounded),
                  title: Text('Reproducir a continuación'),
                ),
              ),
              PopupMenuItem(
                value: _TrackMenuAction.addToEnd,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.queue_music_rounded),
                  title: Text('Agregar al final'),
                ),
              ),
              PopupMenuItem(
                value: _TrackMenuAction.addToPlaylist,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.playlist_add_rounded),
                  title: Text('Agregar a playlist'),
                ),
              ),
              PopupMenuItem(
                value: _TrackMenuAction.editCover,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.photo_library_outlined),
                  title: Text('Cambiar portada'),
                ),
              ),
              PopupMenuItem(
                value: _TrackMenuAction.info,
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.info_outline_rounded),
                  title: Text('Información y compartir'),
                ),
              ),
            ],
          ),
        ],
      ),
      onTap: onTap ?? () => _playFromContext(ref),
      onLongPress: () => showTrackInfoSheet(context, track),
    );
  }

  void _playFromContext(WidgetRef ref) {
    final handler = ref.read(audioHandlerProvider);
    final list = queueContext ?? [track];
    final idx = indexInQueue ?? 0;
    handler.playQueue(list, initialIndex: idx);
  }

  Future<void> _handleMenuAction(
    BuildContext context,
    WidgetRef ref,
    _TrackMenuAction action,
  ) async {
    final handler = ref.read(audioHandlerProvider);
    switch (action) {
      case _TrackMenuAction.playNow:
        _playFromContext(ref);
      case _TrackMenuAction.playNext:
        handler.playNext(track);
        _showToast(context, '“${track.title}” se reproducirá a continuación.');
      case _TrackMenuAction.addToEnd:
        handler.addToQueueEnd(track);
        _showToast(context, '“${track.title}” agregada al final de la cola.');
      case _TrackMenuAction.addToPlaylist:
        showAddToPlaylistSheet(context, track: track);
      case _TrackMenuAction.editCover:
        try {
          final updated = await CoverEditorService.pickAndApplyTrackCover(
            ref: ref,
            track: track,
          );
          if (updated != null && context.mounted) {
            _showToast(
              context,
              'Portada de “${track.title}” actualizada (600×600).',
            );
          }
        } catch (error) {
          if (context.mounted) {
            _showToast(context, 'No se pudo cambiar la portada: $error');
          }
        }
      case _TrackMenuAction.info:
        showTrackInfoSheet(context, track);
    }
  }

  void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }
}
