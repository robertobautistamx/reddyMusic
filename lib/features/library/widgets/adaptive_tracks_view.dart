import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/animations/motion_effects.dart';
import '../../../core/audio/player_provider.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../../shared/widgets/track_info_sheet.dart';
import '../../personalization/models/personalization_models.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../models/library_models.dart';
import 'track_list_tile.dart';

/// Renderizador adaptativo de canciones capaz de mostrar cualquier lista
/// en los **13 estilos de visualización** configurables por sección.
///
/// Conserva la transición animada al cambiar de estilo (`AnimatedSwitcher`)
/// y utiliza `RepaintBoundary` + constructores `builder` para listas de 10,000+ pistas.
class AdaptiveTracksView extends ConsumerStatefulWidget {
  const AdaptiveTracksView({
    super.key,
    required this.tracks,
    required this.sectionKey,
    this.scrollController,
    this.padding = const EdgeInsets.fromLTRB(12, 8, 12, 24),
    this.effectOverride,
  });

  final List<Track> tracks;
  final LibrarySectionKey sectionKey;
  final ScrollController? scrollController;
  final EdgeInsets padding;
  final ScrollEffectType? effectOverride;

  @override
  ConsumerState<AdaptiveTracksView> createState() => _AdaptiveTracksViewState();
}

class _AdaptiveTracksViewState extends ConsumerState<AdaptiveTracksView> {
  PageController? _coverFlowController;
  final ValueNotifier<int> _coverFlowIndex = ValueNotifier<int>(0);

  @override
  void dispose() {
    _coverFlowController?.dispose();
    _coverFlowIndex.dispose();
    super.dispose();
  }

  PageController _ensureCoverFlowController() {
    return _coverFlowController ??= PageController(viewportFraction: 0.68);
  }

  @override
  Widget build(BuildContext context) {
    final personalization = ref.watch(activePersonalizationProvider);
    final config = personalization.viewForSection(widget.sectionKey);
    final motion = personalization.motion;
    final effect = widget.effectOverride ?? motion.libraryEffect;
    final reduceMotion = personalization.reduceHeavyEffects;

    return AnimatedSwitcher(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: KeyedSubtree(
        key: ValueKey(
          '${widget.sectionKey.name}_${config.style.name}_${config.columns}',
        ),
        child: _buildForStyle(context, config, effect, motion, reduceMotion),
      ),
    );
  }

  Widget _buildForStyle(
    BuildContext context,
    SectionViewConfig config,
    ScrollEffectType effect,
    MotionPreferences motion,
    bool reduceMotion,
  ) {
    switch (config.style) {
      case LibraryViewStyle.classicList:
        return _buildList(
          config,
          effect,
          motion,
          reduceMotion,
          compact: config.compactDensity,
        );
      case LibraryViewStyle.compactList:
        return _buildList(config, effect, motion, reduceMotion, compact: true);
      case LibraryViewStyle.extendedList:
        return _buildList(
          config,
          effect,
          motion,
          reduceMotion,
          compact: false,
          extended: true,
        );
      case LibraryViewStyle.grid2:
        return _buildGrid(
          context,
          config,
          effect,
          motion,
          reduceMotion,
          fixedColumns: 2,
        );
      case LibraryViewStyle.grid3:
        return _buildGrid(
          context,
          config,
          effect,
          motion,
          reduceMotion,
          fixedColumns: 3,
        );
      case LibraryViewStyle.grid4:
        return _buildGrid(
          context,
          config,
          effect,
          motion,
          reduceMotion,
          fixedColumns: 4,
        );
      case LibraryViewStyle.adaptiveGrid:
        return _buildGrid(context, config, effect, motion, reduceMotion);
      case LibraryViewStyle.mosaic:
        return _buildMosaic(config, effect, motion, reduceMotion);
      case LibraryViewStyle.waterfall:
        return _buildWaterfall(config, effect, motion, reduceMotion);
      case LibraryViewStyle.horizontalCarousel:
        return _buildHorizontalCarousel(config, effect, motion, reduceMotion);
      case LibraryViewStyle.largeCovers:
        return _buildLargeCovers(config, effect, motion, reduceMotion);
      case LibraryViewStyle.vinylCollection:
        return _buildGrid(
          context,
          config,
          effect,
          motion,
          reduceMotion,
          vinylStyle: true,
        );
      case LibraryViewStyle.coverFlow3d:
        return _buildCoverFlow3d(config, motion, reduceMotion);
    }
  }

  Widget _buildList(
    SectionViewConfig config,
    ScrollEffectType effect,
    MotionPreferences motion,
    bool reduceMotion, {
    required bool compact,
    bool extended = false,
  }) {
    return ListView.builder(
      controller: widget.scrollController,
      padding: EdgeInsets.symmetric(vertical: config.spacing * 0.4),
      itemCount: widget.tracks.length,
      itemBuilder: (context, index) {
        final track = widget.tracks[index];
        return RepaintBoundary(
          child: ScrollEffectItemWrapper(
            index: index,
            effect: effect,
            prefs: motion,
            reduceMotion: reduceMotion,
            child: TrackListTile(
              track: track,
              queueContext: widget.tracks,
              indexInQueue: index,
              showTitle: config.showTitle,
              showArtist: config.showArtist,
              showDuration: config.showDuration,
              showFavoriteBadge: config.showFavoriteBadge,
              coverSize: config.coverSize,
              coverRadius: config.coverRadius,
              compactDensity: compact,
              extendedSubtitle: extended,
            ),
          ),
        );
      },
    );
  }

  Widget _buildGrid(
    BuildContext context,
    SectionViewConfig config,
    ScrollEffectType effect,
    MotionPreferences motion,
    bool reduceMotion, {
    int? fixedColumns,
    bool vinylStyle = false,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols =
            fixedColumns ??
            (constraints.maxWidth >= 900
                ? math.max(config.columns, 4)
                : constraints.maxWidth >= 600
                ? math.max(config.columns, 3)
                : config.columns.clamp(2, 4));
        final spacing = config.spacing;
        final childAspect = config.showTitle || config.showArtist ? 0.76 : 0.96;

        return GridView.builder(
          controller: widget.scrollController,
          padding: widget.padding,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: spacing,
            mainAxisSpacing: spacing,
            childAspectRatio: childAspect,
          ),
          itemCount: widget.tracks.length,
          itemBuilder: (context, index) {
            return RepaintBoundary(
              child: ScrollEffectItemWrapper(
                index: index,
                effect: effect,
                prefs: motion,
                reduceMotion: reduceMotion,
                child: _TrackGridCard(
                  track: widget.tracks[index],
                  queueContext: widget.tracks,
                  index: index,
                  config: config,
                  vinylStyle: vinylStyle,
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildMosaic(
    SectionViewConfig config,
    ScrollEffectType effect,
    MotionPreferences motion,
    bool reduceMotion,
  ) {
    return GridView.builder(
      controller: widget.scrollController,
      padding: widget.padding,
      gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 175,
        crossAxisSpacing: config.spacing * 0.65,
        mainAxisSpacing: config.spacing * 0.65,
        childAspectRatio: 0.92,
      ),
      itemCount: widget.tracks.length,
      itemBuilder: (context, index) {
        final track = widget.tracks[index];
        return RepaintBoundary(
          child: ScrollEffectItemWrapper(
            index: index,
            effect: effect,
            prefs: motion,
            reduceMotion: reduceMotion,
            child: _MosaicOverlayTile(
              track: track,
              queueContext: widget.tracks,
              index: index,
              config: config,
            ),
          ),
        );
      },
    );
  }

  Widget _buildWaterfall(
    SectionViewConfig config,
    ScrollEffectType effect,
    MotionPreferences motion,
    bool reduceMotion,
  ) {
    final left = <int>[];
    final right = <int>[];
    for (var i = 0; i < widget.tracks.length; i++) {
      if (i.isEven) {
        left.add(i);
      } else {
        right.add(i);
      }
    }

    return ListView.builder(
      controller: widget.scrollController,
      padding: widget.padding,
      itemCount: math.max(left.length, right.length),
      itemBuilder: (context, row) {
        final lIdx = row < left.length ? left[row] : null;
        final rIdx = row < right.length ? right[row] : null;
        return Padding(
          padding: EdgeInsets.only(bottom: config.spacing),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (lIdx != null)
                Expanded(
                  child: SizedBox(
                    height: row.isEven ? 215 : 185,
                    child: _TrackGridCard(
                      track: widget.tracks[lIdx],
                      queueContext: widget.tracks,
                      index: lIdx,
                      config: config,
                    ),
                  ),
                ),
              SizedBox(width: config.spacing),
              if (rIdx != null)
                Expanded(
                  child: SizedBox(
                    height: row.isEven ? 185 : 215,
                    child: _TrackGridCard(
                      track: widget.tracks[rIdx],
                      queueContext: widget.tracks,
                      index: rIdx,
                      config: config,
                    ),
                  ),
                )
              else
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHorizontalCarousel(
    SectionViewConfig config,
    ScrollEffectType effect,
    MotionPreferences motion,
    bool reduceMotion,
  ) {
    return ListView(
      controller: widget.scrollController,
      padding: widget.padding,
      children: [
        SizedBox(
          height: 235,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: math.min(widget.tracks.length, 60),
            separatorBuilder: (_, _) => SizedBox(width: config.spacing),
            itemBuilder: (context, index) {
              return SizedBox(
                width: 165,
                child: _TrackGridCard(
                  track: widget.tracks[index],
                  queueContext: widget.tracks,
                  index: index,
                  config: config,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < math.min(widget.tracks.length, 40); i++)
          TrackListTile(
            track: widget.tracks[i],
            queueContext: widget.tracks,
            indexInQueue: i,
            compactDensity: true,
          ),
      ],
    );
  }

  Widget _buildLargeCovers(
    SectionViewConfig config,
    ScrollEffectType effect,
    MotionPreferences motion,
    bool reduceMotion,
  ) {
    return ListView.separated(
      controller: widget.scrollController,
      padding: widget.padding,
      itemCount: widget.tracks.length,
      separatorBuilder: (_, _) => SizedBox(height: config.spacing + 4),
      itemBuilder: (context, index) {
        final track = widget.tracks[index];
        return RepaintBoundary(
          child: ScrollEffectItemWrapper(
            index: index,
            effect: effect,
            prefs: motion,
            reduceMotion: reduceMotion,
            child: _LargeCoverRowCard(
              track: track,
              queueContext: widget.tracks,
              index: index,
              config: config,
            ),
          ),
        );
      },
    );
  }

  Widget _buildCoverFlow3d(
    SectionViewConfig config,
    MotionPreferences motion,
    bool reduceMotion,
  ) {
    final controller = _ensureCoverFlowController();

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const SizedBox(height: 12),
        SizedBox(
          height: 290,
          child: PageView.builder(
            controller: controller,
            itemCount: widget.tracks.length,
            onPageChanged: (index) => _coverFlowIndex.value = index,
            itemBuilder: (context, index) {
              final track = widget.tracks[index];
              final card = GestureDetector(
                onTap: () => ref
                    .read(audioHandlerProvider)
                    .playQueue(widget.tracks, initialIndex: index),
                onLongPress: () => showTrackInfoSheet(context, track),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(config.coverRadius + 4),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: TrackCover(
                      coverPath: track.coverPath,
                      size: 260,
                      borderRadius: config.coverRadius + 4,
                      iconSize: 64,
                    ),
                  ),
                ),
              );
              return Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 16,
                ),
                child: AnimatedBuilder(
                  animation: controller,
                  child: card,
                  builder: (context, child) {
                    final page =
                        controller.positions.length == 1 &&
                            controller.position.hasContentDimensions
                        ? (controller.page ?? controller.initialPage.toDouble())
                        : controller.initialPage.toDouble();
                    return MotionEffects.transformPageItem(
                      context: context,
                      effect: ScrollEffectType.coverFlow,
                      prefs: motion,
                      delta: page - index,
                      reduceMotion: reduceMotion,
                      child: child ?? const SizedBox.shrink(),
                    );
                  },
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        ValueListenableBuilder<int>(
          valueListenable: _coverFlowIndex,
          builder: (context, rawIdx, _) {
            final activeIdx = rawIdx.clamp(0, widget.tracks.length - 1);
            final activeTrack = widget.tracks[activeIdx];
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  Text(
                    activeTrack.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${activeTrack.artist} · ${activeTrack.album}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: () => ref
                        .read(audioHandlerProvider)
                        .playQueue(widget.tracks, initialIndex: activeIdx),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Reproducir selección'),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class _TrackGridCard extends ConsumerWidget {
  const _TrackGridCard({
    required this.track,
    required this.queueContext,
    required this.index,
    required this.config,
    this.vinylStyle = false,
  });

  final Track track;
  final List<Track> queueContext;
  final int index;
  final SectionViewConfig config;
  final bool vinylStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tokens = ReddyColorTokens.of(context);
    final isCurrent = ref.watch(
      playerStateProvider.select((s) => s.currentTrack?.id == track.id),
    );

    return InkWell(
      borderRadius: BorderRadius.circular(config.coverRadius + 2),
      onTap: () => ref
          .read(audioHandlerProvider)
          .playQueue(queueContext, initialIndex: index),
      onLongPress: () => showTrackInfoSheet(context, track),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (vinylStyle)
                  Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF141519),
                          border: Border.all(
                            color: isCurrent
                                ? cs.primary
                                : cs.outlineVariant.withAlpha(80),
                            width: isCurrent ? 2 : 1,
                          ),
                        ),
                        child: ClipOval(
                          child: TrackCover(
                            coverPath: track.coverPath,
                            size: 160,
                            borderRadius: 999,
                            iconSize: 34,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(config.coverRadius),
                      border: isCurrent
                          ? Border.all(color: cs.primary, width: 2)
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(config.coverRadius),
                      child: TrackCover(
                        coverPath: track.coverPath,
                        size: 200,
                        borderRadius: config.coverRadius,
                        iconSize: 36,
                      ),
                    ),
                  ),
                if (config.showFavoriteBadge && track.isFavorite)
                  Positioned(
                    top: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(140),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.favorite_rounded,
                        size: 13,
                        color: tokens.favoriteColor,
                      ),
                    ),
                  ),
                if (config.showDuration && track.durationMs > 0 && !vinylStyle)
                  Positioned(
                    bottom: 6,
                    right: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withAlpha(155),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        formatDurationMs(track.durationMs),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: Colors.white,
                          fontSize: 10,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (config.showTitle || config.showArtist) ...[
            const SizedBox(height: 6),
            if (config.showTitle)
              Text(
                track.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w600,
                  color: isCurrent ? cs.primary : null,
                ),
              ),
            if (config.showArtist)
              Text(
                track.artist,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _MosaicOverlayTile extends ConsumerWidget {
  const _MosaicOverlayTile({
    required this.track,
    required this.queueContext,
    required this.index,
    required this.config,
  });

  final Track track;
  final List<Track> queueContext;
  final int index;
  final SectionViewConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(config.coverRadius),
      onTap: () => ref
          .read(audioHandlerProvider)
          .playQueue(queueContext, initialIndex: index),
      onLongPress: () => showTrackInfoSheet(context, track),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(config.coverRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            TrackCover(
              coverPath: track.coverPath,
              size: 190,
              borderRadius: config.coverRadius,
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black.withAlpha(190)],
                  stops: const [0.45, 1.0],
                ),
              ),
            ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (config.showTitle)
                    Text(
                      track.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  if (config.showArtist)
                    Text(
                      track.artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LargeCoverRowCard extends ConsumerWidget {
  const _LargeCoverRowCard({
    required this.track,
    required this.queueContext,
    required this.index,
    required this.config,
  });

  final Track track;
  final List<Track> queueContext;
  final int index;
  final SectionViewConfig config;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tokens = ReddyColorTokens.of(context);

    return InkWell(
      borderRadius: BorderRadius.circular(config.coverRadius + 2),
      onTap: () => ref
          .read(audioHandlerProvider)
          .playQueue(queueContext, initialIndex: index),
      onLongPress: () => showTrackInfoSheet(context, track),
      child: Row(
        children: [
          TrackCover(
            coverPath: track.coverPath,
            size: 86,
            borderRadius: config.coverRadius,
            iconSize: 34,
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
                const SizedBox(height: 3),
                Text(
                  '${track.artist} · ${track.album}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                if (config.showDuration && track.durationMs > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    formatDurationMs(track.durationMs),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            onPressed: () => toggleTrackFavorite(ref, track),
            icon: Icon(
              track.isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: track.isFavorite
                  ? tokens.favoriteColor
                  : cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
