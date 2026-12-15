import 'package:flutter/material.dart';

import '../../../shared/widgets/track_cover.dart';
import '../models/library_models.dart';

/// Cuadrícula adaptativa y virtualizada de álbumes (`GridView.builder`).
///
/// Usa `SliverGridDelegateWithMaxCrossAxisExtent` para mostrar automáticamente
/// 2 columnas en celular y 4–6 columnas en Windows Desktop.
class AlbumsGrid extends StatelessWidget {
  const AlbumsGrid({
    super.key,
    required this.albums,
    required this.onAlbumSelected,
  });

  final List<AlbumSummary> albums;
  final void Function(AlbumSummary album) onAlbumSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 210,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.68,
      ),
      itemCount: albums.length,
      itemBuilder: (context, index) {
        final album = albums[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => onAlbumSelected(album),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => TrackCover(
                      coverPath: album.coverPath,
                      size: constraints.maxWidth,
                      borderRadius: 0,
                      iconSize: 44,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        album.album,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        album.artist,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${album.trackCount} ${album.trackCount == 1 ? 'canción' : 'canciones'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
