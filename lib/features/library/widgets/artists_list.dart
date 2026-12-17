import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/widgets/track_cover.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../models/library_models.dart';

class ArtistsList extends ConsumerWidget {
  const ArtistsList({
    super.key,
    required this.artists,
    required this.onArtistSelected,
  });

  final List<ArtistSummary> artists;
  final void Function(ArtistSummary artist) onArtistSelected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);

    return ListView.builder(
      padding: const EdgeInsets.symmetric(vertical: 8),
      itemCount: artists.length,
      itemBuilder: (context, index) {
        final artist = artists[index];
        final albumsLabel =
            '${artist.albumCount} ${artist.albumCount == 1 ? strings.tr('álbum', 'album') : strings.tr('álbumes', 'albums')}';
        final tracksLabel =
            '${artist.trackCount} ${artist.trackCount == 1 ? strings.tr('canción', 'song') : strings.tr('canciones', 'songs')}';

        return ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 4,
          ),
          leading: TrackCover(
            coverPath: artist.coverPath,
            size: 48,
            borderRadius: 24,
            iconSize: 22,
          ),
          title: Text(
            artist.artist,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            '$albumsLabel · $tracksLabel',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => onArtistSelected(artist),
        );
      },
    );
  }
}
