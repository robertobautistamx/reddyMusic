import 'package:flutter/material.dart';

import '../../../shared/widgets/track_cover.dart';

/// Muestra la portada personalizada de una playlist, o un mosaico automático 2x2
/// con las portadas de sus canciones cuando hay 2 o más distintas.
class PlaylistCoverMosaic extends StatelessWidget {
  const PlaylistCoverMosaic({
    super.key,
    this.customCoverPath,
    this.mosaicCovers = const [],
    this.size = 62,
    this.borderRadius = 10,
  });

  final String? customCoverPath;
  final List<String> mosaicCovers;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    if (customCoverPath != null && customCoverPath!.isNotEmpty) {
      return TrackCover(
        coverPath: customCoverPath,
        size: size,
        borderRadius: borderRadius,
        iconSize: size * 0.44,
      );
    }

    if (mosaicCovers.length < 2) {
      return TrackCover(
        coverPath: mosaicCovers.isNotEmpty ? mosaicCovers.first : null,
        size: size,
        borderRadius: borderRadius,
        iconSize: size * 0.44,
      );
    }

    final cells = <String>[
      mosaicCovers[0],
      mosaicCovers[1],
      mosaicCovers.length > 2 ? mosaicCovers[2] : mosaicCovers[1],
      mosaicCovers.length > 3 ? mosaicCovers[3] : mosaicCovers[0],
    ];
    final half = size / 2;

    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: SizedBox(
        width: size,
        height: size,
        child: Column(
          children: [
            Row(
              children: [
                TrackCover(coverPath: cells[0], size: half, borderRadius: 0),
                TrackCover(coverPath: cells[1], size: half, borderRadius: 0),
              ],
            ),
            Row(
              children: [
                TrackCover(coverPath: cells[2], size: half, borderRadius: 0),
                TrackCover(coverPath: cells[3], size: half, borderRadius: 0),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
