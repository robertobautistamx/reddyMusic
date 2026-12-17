import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/animations/motion_effects.dart';
import '../../../core/audio/audio_effects_state.dart';
import '../../../core/audio/player_provider.dart';
import '../../../core/audio/player_state.dart';
import '../../../core/database/app_database.dart';
import '../../../core/scanner/cover_editor_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/track_info_sheet.dart';
import '../../audio_advanced/audio_advanced_screen.dart';
import '../../library/models/library_models.dart';
import '../../library/screens/album_detail_screen.dart';
import '../../library/screens/artist_detail_screen.dart';
import '../../lyrics/lyrics_screen.dart';
import '../../personalization/models/personalization_models.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../playlists/widgets/add_to_playlist_sheet.dart';
import '../widgets/music_visualizer.dart';
import '../widgets/player_artwork_designs.dart';
import 'driving_mode_screen.dart';
import 'queue_sheet.dart';

class NowPlayingScreen extends ConsumerStatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  ConsumerState<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends ConsumerState<NowPlayingScreen>
    with SingleTickerProviderStateMixin {
  PageController? _pageController;
  int _lastSyncedQueueIndex = -1;
  bool _isProgrammaticJump = false;
  bool _controlsVisible = true;
  bool _touchLocked = false;
  bool _showHeartBurst = false;
  Timer? _heartTimer;
  double? _lastDoubleTapLocalX;
  int? _seekFeedbackSeconds;
  Timer? _seekFeedbackTimer;
  final ValueNotifier<double> _dragOffsetY = ValueNotifier<double>(0.0);
  late final AnimationController _dragResetController;
  Animation<double>? _dragResetAnim;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    final initialIndex = ref
        .read(playerStateProvider)
        .currentIndex
        .clamp(0, 999999);
    _lastSyncedQueueIndex = initialIndex;
    _pageController = PageController(initialPage: initialIndex);
    _dragResetController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 220),
        )..addListener(() {
          final anim = _dragResetAnim;
          if (anim != null) {
            _dragOffsetY.value = anim.value;
          }
        });
  }

  @override
  void dispose() {
    _heartTimer?.cancel();
    _seekFeedbackTimer?.cancel();
    _dragResetController.dispose();
    _dragOffsetY.dispose();
    _pageController?.dispose();
    super.dispose();
  }

  void _handleDismissDragUpdate(DragUpdateDetails details) {
    if (_touchLocked || _isDismissing) return;
    if (_dragResetController.isAnimating) {
      _dragResetController.stop();
    }
    final next = (_dragOffsetY.value + details.delta.dy).clamp(0.0, 1200.0);
    _dragOffsetY.value = next;
  }

  void _handleDismissDragEnd(DragEndDetails details, double viewportHeight) {
    if (_touchLocked || _isDismissing) return;
    final velocity = details.primaryVelocity ?? 0.0;
    final threshold = viewportHeight * 0.22;
    if (_dragOffsetY.value > threshold || velocity > 420.0) {
      _isDismissing = true;
      Navigator.of(context).pop();
      return;
    }
    _animateDragBackToZero();
  }

  void _animateDragBackToZero() {
    if (_dragOffsetY.value <= 0.5) {
      _dragOffsetY.value = 0.0;
      return;
    }
    _dragResetAnim = Tween<double>(begin: _dragOffsetY.value, end: 0.0).animate(
      CurvedAnimation(parent: _dragResetController, curve: Curves.easeOutCubic),
    );
    _dragResetController.forward(from: 0.0);
  }

  Future<void> _precacheAdjacentCovers(
    List<Track> queue,
    int currentIndex,
  ) async {
    if (!mounted) return;
    for (final idx in [currentIndex - 1, currentIndex + 1]) {
      if (idx >= 0 && idx < queue.length) {
        final coverPath = queue[idx].coverPath;
        if (coverPath != null && coverPath.isNotEmpty) {
          final file = File(coverPath);
          if (await file.exists() && mounted) {
            await precacheImage(
              ResizeImage(FileImage(file), width: 420),
              context,
            );
          }
        }
      }
    }
  }

  void _syncPageControllerToState(PlayerUiState state) {
    if (state.queue.isEmpty || state.currentIndex < 0) return;
    if (state.currentIndex == _lastSyncedQueueIndex) return;
    _lastSyncedQueueIndex = state.currentIndex;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_precacheAdjacentCovers(state.queue, state.currentIndex));
      final c = _pageController;
      if (c == null || !c.hasClients) return;
      final currentPage = (c.page ?? c.initialPage.toDouble()).round();
      if (currentPage == state.currentIndex) return;
      _isProgrammaticJump = true;
      final reduceMotion = ref
          .read(activePersonalizationProvider)
          .reduceHeavyEffects;
      if (reduceMotion || (currentPage - state.currentIndex).abs() > 2) {
        c.jumpToPage(state.currentIndex);
        _isProgrammaticJump = false;
      } else {
        c
            .animateToPage(
              state.currentIndex,
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
            )
            .whenComplete(() => _isProgrammaticJump = false);
      }
    });
  }

  void _handleUserPageChanged(int newPage, PlayerUiState state) {
    if (_isProgrammaticJump) return;
    if (newPage < 0 || newPage >= state.queue.length) return;
    if (newPage == state.currentIndex) return;

    _lastSyncedQueueIndex = newPage;

    final prefs = ref.read(activePersonalizationProvider);
    if (!prefs.swipeHintSeen) {
      ref
          .read(personalizationProvider.notifier)
          .modify((c) => c.copyWith(swipeHintSeen: true));
    }
    unawaited(_precacheAdjacentCovers(state.queue, newPage));
    ref.read(audioHandlerProvider).playAtIndex(newPage, autoPlay: true);
  }

  void _triggerDoubleTapFavorite(Track track) {
    toggleTrackFavorite(ref, track);
    _heartTimer?.cancel();
    setState(() => _showHeartBurst = true);
    _heartTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _showHeartBurst = false);
    });
  }

  void _triggerSeekBySeconds(int deltaSeconds) {
    final handler = ref.read(audioHandlerProvider);
    final current =
        ref.read(playerPositionProvider).asData?.value ??
        handler.currentPosition;
    final state = ref.read(playerStateProvider);
    final total = state.effectiveDuration;
    final rawTarget = current + Duration(seconds: deltaSeconds);
    final clampedMs = total.inMilliseconds > 0
        ? rawTarget.inMilliseconds.clamp(0, total.inMilliseconds)
        : rawTarget.inMilliseconds.clamp(0, 1 << 30);
    unawaited(handler.seek(Duration(milliseconds: clampedMs)));

    _seekFeedbackTimer?.cancel();
    setState(() => _seekFeedbackSeconds = deltaSeconds);
    _seekFeedbackTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _seekFeedbackSeconds = null);
    });
  }

  void _openArtist(Track track) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArtistDetailScreen(
          artist: ArtistSummary(
            artist: track.artist,
            trackCount: 1,
            albumCount: 1,
            coverPath: track.coverPath,
          ),
        ),
      ),
    );
  }

  void _openAlbum(Track track) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AlbumDetailScreen(
          album: AlbumSummary(
            album: track.album,
            artist: track.artist,
            trackCount: 1,
            totalDurationMs: track.durationMs,
            coverPath: track.coverPath,
          ),
        ),
      ),
    );
  }

  Future<void> _showQuickDesignPicker(AppPersonalization prefs) async {
    final strings = ref.read(appStringsProvider);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Text(
            strings.tr('Diseño del reproductor', 'Player design'),
            style: Theme.of(ctx).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final style in PlayerDesignStyle.curatedStyles)
                ChoiceChip(
                  label: Text(strings.translate(style.label)),
                  selected: prefs.playerDesign == style,
                  onSelected: (_) {
                    ref
                        .read(personalizationProvider.notifier)
                        .modify((c) => c.copyWith(playerDesign: style));
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            strings.tr(
              'Cambio de canción por gestos',
              'Swipe gesture track change',
            ),
            style: Theme.of(ctx).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final mode in PlayerScrollNavigationMode.values)
                ChoiceChip(
                  label: Text(strings.translate(mode.label)),
                  selected: prefs.playerScrollMode == mode,
                  onSelected: (_) {
                    ref
                        .read(personalizationProvider.notifier)
                        .modify((c) => c.copyWith(playerScrollMode: mode));
                    Navigator.of(ctx).pop();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _showSpeedSheet(double currentSpeed) async {
    final strings = ref.read(appStringsProvider);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.tr('Velocidad de reproducción', 'Playback speed'),
              style: Theme.of(ctx).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final spd in const [0.75, 0.9, 1.0, 1.15, 1.25, 1.5, 2.0])
                  ChoiceChip(
                    label: Text('${spd}x'),
                    selected: (currentSpeed - spd).abs() < 0.03,
                    onSelected: (_) {
                      ref.read(audioHandlerProvider).setSpeed(spd);
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showSleepTimerQuickSheet(PlayerUiState state) async {
    final strings = ref.read(appStringsProvider);
    final handler = ref.read(audioHandlerProvider);
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              strings.tr('Temporizador de apagado', 'Sleep timer'),
              style: Theme.of(ctx).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final m in const [10, 15, 30, 45, 60])
                  ActionChip(
                    label: Text('$m min'),
                    onPressed: () {
                      handler.setSleepTimerDuration(Duration(minutes: m));
                      Navigator.of(ctx).pop();
                    },
                  ),
                ActionChip(
                  label: Text(strings.tr('Al terminar canción', 'End of song')),
                  onPressed: () {
                    handler.setSleepTimerMode(SleepTimerMode.endOfTrack);
                    Navigator.of(ctx).pop();
                  },
                ),
                ActionChip(
                  label: Text(strings.tr('Al terminar cola', 'End of queue')),
                  onPressed: () {
                    handler.setSleepTimerMode(SleepTimerMode.endOfPlaylist);
                    Navigator.of(ctx).pop();
                  },
                ),
                if (state.isSleepTimerActive)
                  ActionChip(
                    avatar: const Icon(Icons.close_rounded, size: 16),
                    label: Text(strings.tr('Desactivar', 'Turn off')),
                    onPressed: () {
                      handler.cancelSleepTimer();
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tokens = ReddyColorTokens.of(context);
    final state = ref.watch(playerStateProvider);
    final handler = ref.read(audioHandlerProvider);
    final prefs = ref.watch(activePersonalizationProvider);
    final palette = prefs.useDynamicCoverColors
        ? ref.watch(currentTrackPaletteProvider).asData?.value
        : null;

    _syncPageControllerToState(state);

    final track = state.currentTrack;
    if (track == null) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.tr('Reproductor', 'Player'))),
        body: Center(
          child: Text(
            strings.tr('No hay ninguna canción activa.', 'No active song.'),
          ),
        ),
      );
    }

    final isFavorite = ref
        .watch(trackFavoriteStatusProvider(track.id))
        .maybeWhen(data: (v) => v, orElse: () => track.isFavorite);

    final isDesktop =
        !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);
    final isAmoledStyle =
        prefs.playerDesign == PlayerDesignStyle.amoled ||
        prefs.themePreset == ThemePresetId.amoled;
    final reduceMotion = prefs.reduceHeavyEffects;
    final rawAccent = (prefs.useDynamicCoverColors && palette != null)
        ? palette.vibrant
        : cs.primary;

    final useDarkForeground =
        isAmoledStyle ||
        prefs.useDynamicCoverColors ||
        theme.brightness == Brightness.dark;
    final accentHsl = HSLColor.fromColor(rawAccent);
    final accentColor = (useDarkForeground && accentHsl.lightness < 0.48)
        ? accentHsl
              .withLightness(0.56)
              .withSaturation(accentHsl.saturation.clamp(0.35, 0.90))
              .toColor()
        : rawAccent;
    final playButtonFg = accentColor.computeLuminance() > 0.45
        ? Colors.black
        : Colors.white;
    final fgColor = useDarkForeground ? Colors.white : cs.onSurface;
    final fgSubtle = useDarkForeground
        ? Colors.white.withAlpha(185)
        : cs.onSurfaceVariant;

    final bgTop = isAmoledStyle
        ? Colors.black
        : (prefs.useDynamicCoverColors && palette != null)
        ? palette.darkMuted
        : cs.surface;
    final bgBottom = isAmoledStyle
        ? Colors.black
        : (prefs.useDynamicCoverColors && palette != null)
        ? Color.lerp(palette.dominant, Colors.black, 0.72)!
        : cs.surface;

    final allowSwipePaging =
        !_touchLocked &&
        (prefs.playerScrollMode == PlayerScrollNavigationMode.vertical ||
            prefs.playerScrollMode == PlayerScrollNavigationMode.horizontal) &&
        state.queue.length > 1;
    final scrollAxis =
        prefs.playerScrollMode == PlayerScrollNavigationMode.horizontal
        ? Axis.horizontal
        : Axis.vertical;

    final viewportHeight = MediaQuery.sizeOf(context).height;
    final playerScaffold = Scaffold(
      backgroundColor: bgBottom,
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedContainer(
            duration: reduceMotion
                ? Duration.zero
                : const Duration(milliseconds: 360),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [bgTop, bgBottom],
              ),
            ),
          ),
          if (prefs.playerBlurBackground &&
              !isAmoledStyle &&
              !reduceMotion &&
              track.coverPath != null &&
              track.coverPath!.isNotEmpty)
            Positioned.fill(
              child: RepaintBoundary(
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(
                    sigmaX: prefs.playerBlurSigma.clamp(4, 18),
                    sigmaY: prefs.playerBlurSigma.clamp(4, 18),
                  ),
                  child: Image.file(
                    File(track.coverPath!),
                    fit: BoxFit.cover,
                    cacheWidth: 128,
                    gaplessPlayback: true,
                    color: const Color.fromARGB(61, 255, 255, 255),
                    colorBlendMode: BlendMode.modulate,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),

          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final artworkSize = (constraints.maxHeight * 0.36).clamp(
                  170.0,
                  constraints.maxWidth * 0.78,
                );

                return Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 6, bottom: 2),
                          child: Container(
                            width: 36,
                            height: 4,
                            decoration: BoxDecoration(
                              color: fgSubtle.withAlpha(110),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 0, 8, 0),
                          child: Row(
                            children: [
                              IconButton(
                                tooltip: strings.tr('Minimizar', 'Minimize'),
                                icon: Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  color: fgColor,
                                  size: 30,
                                ),
                                onPressed: _touchLocked
                                    ? null
                                    : () => Navigator.of(context).pop(),
                              ),
                              Expanded(
                                child: Column(
                                  children: [
                                    Text(
                                      strings.tr(
                                        'REPRODUCIENDO',
                                        'NOW PLAYING',
                                      ),
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                            color: fgSubtle,
                                            letterSpacing: 1.3,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    Text(
                                      '${state.currentIndex + 1} / ${state.queue.length}',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(color: fgSubtle),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                tooltip: strings.tr(
                                  'Estilos y gestos',
                                  'Styles and gestures',
                                ),
                                icon: Icon(
                                  Icons.style_outlined,
                                  color: fgColor,
                                ),
                                onPressed: _touchLocked
                                    ? null
                                    : () => _showQuickDesignPicker(prefs),
                              ),
                              PopupMenuButton<String>(
                                tooltip: strings.tr('Opciones', 'Options'),
                                icon: Icon(
                                  Icons.more_vert_rounded,
                                  color: fgColor,
                                ),
                                enabled: !_touchLocked,
                                onSelected: (value) async {
                                  switch (value) {
                                    case 'playlist':
                                      showAddToPlaylistSheet(
                                        context,
                                        track: track,
                                      );
                                    case 'cover':
                                      try {
                                        final updated =
                                            await CoverEditorService.pickAndApplyTrackCover(
                                              ref: ref,
                                              track: track,
                                            );
                                        if (updated != null && mounted) {
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  strings.tr(
                                                    'Portada actualizada (600×600).',
                                                    'Cover updated (600×600).',
                                                  ),
                                                ),
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                        }
                                      } catch (error) {
                                        if (mounted) {
                                          ScaffoldMessenger.of(context)
                                            ..hideCurrentSnackBar()
                                            ..showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  strings.tr(
                                                    'No se pudo cambiar la portada: $error',
                                                    'Could not change cover: $error',
                                                  ),
                                                ),
                                                behavior:
                                                    SnackBarBehavior.floating,
                                              ),
                                            );
                                        }
                                      }
                                    case 'info':
                                      showTrackInfoSheet(context, track);
                                    case 'driving':
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) =>
                                              const DrivingModeScreen(),
                                        ),
                                      );
                                    case 'lock':
                                      setState(() => _touchLocked = true);
                                  }
                                },
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'playlist',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        Icons.playlist_add_rounded,
                                      ),
                                      title: Text(
                                        strings.tr(
                                          'Agregar a playlist',
                                          'Add to playlist',
                                        ),
                                      ),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'cover',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        Icons.photo_library_outlined,
                                      ),
                                      title: Text(
                                        strings.tr(
                                          'Cambiar portada (1:1)',
                                          'Change cover (1:1)',
                                        ),
                                      ),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'driving',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        Icons.directions_car_outlined,
                                      ),
                                      title: Text(
                                        strings.tr(
                                          'Modo conducción',
                                          'Driving mode',
                                        ),
                                      ),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'lock',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(Icons.lock_outline),
                                      title: Text(
                                        strings.tr(
                                          'Bloquear controles táctiles',
                                          'Lock touch controls',
                                        ),
                                      ),
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'info',
                                    child: ListTile(
                                      dense: true,
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                        Icons.info_outline_rounded,
                                      ),
                                      title: Text(
                                        strings.tr(
                                          'Información y compartir',
                                          'Info and share',
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        Expanded(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              PageView.builder(
                                controller: _pageController,
                                scrollDirection: scrollAxis,
                                physics: allowSwipePaging
                                    ? const PageScrollPhysics()
                                    : const NeverScrollableScrollPhysics(),
                                itemCount: state.queue.length,
                                onPageChanged: (page) =>
                                    _handleUserPageChanged(page, state),
                                itemBuilder: (context, index) {
                                  final itemTrack = state.queue[index];
                                  final controller = _pageController!;
                                  final stage = PlayerArtworkStage(
                                    track: itemTrack,
                                    designStyle: prefs.playerDesign,
                                    isPlaying:
                                        state.isPlaying &&
                                        index == state.currentIndex,
                                    accentColor: accentColor,
                                    visualizerPrefs: prefs.visualizer,
                                    reduceMotion: reduceMotion,
                                    maxSize: artworkSize,
                                    heroTag: index == state.currentIndex
                                        ? 'now_playing_cover_${itemTrack.id}'
                                        : null,
                                    lyricsPreviewText: itemTrack.embeddedLyrics,
                                    onOpenLyrics: () {
                                      Navigator.of(context).push(
                                        MaterialPageRoute<void>(
                                          builder: (_) => LyricsScreen(
                                            trackOverride: itemTrack,
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                  return Center(
                                    child: GestureDetector(
                                      onTap: _touchLocked
                                          ? null
                                          : () {
                                              if (prefs
                                                  .tapCoverTogglesControls) {
                                                setState(
                                                  () => _controlsVisible =
                                                      !_controlsVisible,
                                                );
                                              }
                                            },
                                      onDoubleTapDown: _touchLocked
                                          ? null
                                          : (details) {
                                              _lastDoubleTapLocalX =
                                                  details.localPosition.dx;
                                            },
                                      onDoubleTap: _touchLocked
                                          ? null
                                          : () {
                                              final tapX = _lastDoubleTapLocalX;
                                              final zoneWidth = artworkSize;
                                              if (tapX != null &&
                                                  zoneWidth > 0) {
                                                if (tapX < zoneWidth * 0.32) {
                                                  _triggerSeekBySeconds(-10);
                                                  return;
                                                }
                                                if (tapX > zoneWidth * 0.68) {
                                                  _triggerSeekBySeconds(10);
                                                  return;
                                                }
                                              }
                                              _triggerDoubleTapFavorite(
                                                itemTrack,
                                              );
                                            },
                                      onLongPress: _touchLocked
                                          ? null
                                          : () => showTrackInfoSheet(
                                              context,
                                              itemTrack,
                                            ),
                                      child: AnimatedBuilder(
                                        animation: controller,
                                        child: stage,
                                        builder: (context, child) {
                                          final page =
                                              controller.positions.length ==
                                                      1 &&
                                                  controller
                                                      .position
                                                      .hasContentDimensions
                                              ? (controller.page ??
                                                    controller.initialPage
                                                        .toDouble())
                                              : controller.initialPage
                                                    .toDouble();
                                          return MotionEffects.transformPageItem(
                                            context: context,
                                            effect:
                                                prefs.motion.trackChangeEffect,
                                            prefs: prefs.motion,
                                            delta: page - index,
                                            reduceMotion: reduceMotion,
                                            child:
                                                child ??
                                                const SizedBox.shrink(),
                                          );
                                        },
                                      ),
                                    ),
                                  );
                                },
                              ),

                              IgnorePointer(
                                child: AnimatedScale(
                                  scale: _showHeartBurst ? 1.15 : 0.0,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOutBack,
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 72,
                                    color: tokens.favoriteColor.withAlpha(235),
                                  ),
                                ),
                              ),

                              if (_seekFeedbackSeconds != null)
                                Positioned(
                                  left: _seekFeedbackSeconds! < 0 ? 24 : null,
                                  right: _seekFeedbackSeconds! > 0 ? 24 : null,
                                  child: IgnorePointer(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withAlpha(165),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            _seekFeedbackSeconds! < 0
                                                ? Icons.replay_10_rounded
                                                : Icons.forward_10_rounded,
                                            color: Colors.white,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            _seekFeedbackSeconds! < 0
                                                ? '-10 s'
                                                : '+10 s',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),

                              if (!prefs.swipeHintSeen && allowSwipePaging)
                                Positioned(
                                  bottom: 8,
                                  child: GestureDetector(
                                    onTap: () => ref
                                        .read(personalizationProvider.notifier)
                                        .modify(
                                          (c) =>
                                              c.copyWith(swipeHintSeen: true),
                                        ),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 6,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withAlpha(140),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            scrollAxis == Axis.vertical
                                                ? Icons.swap_vert_rounded
                                                : Icons.swap_horiz_rounded,
                                            size: 16,
                                            color: Colors.white,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            scrollAxis == Axis.vertical
                                                ? strings.tr(
                                                    'Desliza arriba o abajo para cambiar de canción',
                                                    'Swipe up or down to change song',
                                                  )
                                                : strings.tr(
                                                    'Desliza a los lados para cambiar de canción',
                                                    'Swipe left or right to change song',
                                                  ),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),

                        if (prefs.visualizer.enabled &&
                            !prefs.visualizer.behindCover &&
                            prefs.playerDesign != PlayerDesignStyle.visualizer)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),
                            child: MusicVisualizerWidget(
                              prefs: prefs.visualizer,
                              isPlaying: state.isPlaying,
                              accentColor: accentColor,
                              reduceMotion: reduceMotion,
                            ),
                          ),

                        AnimatedOpacity(
                          opacity: _controlsVisible ? 1.0 : 0.12,
                          duration: const Duration(milliseconds: 220),
                          child: IgnorePointer(
                            ignoring: !_controlsVisible || _touchLocked,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(22, 6, 22, 14),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              track.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: theme
                                                  .textTheme
                                                  .headlineSmall
                                                  ?.copyWith(
                                                    color: fgColor,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: -0.3,
                                                  ),
                                            ),
                                            const SizedBox(height: 2),
                                            Row(
                                              children: [
                                                Flexible(
                                                  child: InkWell(
                                                    onTap: () =>
                                                        _openArtist(track),
                                                    child: Text(
                                                      track.artist,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: theme
                                                          .textTheme
                                                          .bodyMedium
                                                          ?.copyWith(
                                                            color: fgSubtle,
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  ' · ',
                                                  style: TextStyle(
                                                    color: fgSubtle,
                                                  ),
                                                ),
                                                Flexible(
                                                  child: InkWell(
                                                    onTap: () =>
                                                        _openAlbum(track),
                                                    child: Text(
                                                      track.album,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: theme
                                                          .textTheme
                                                          .bodyMedium
                                                          ?.copyWith(
                                                            color: fgSubtle,
                                                          ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: isFavorite
                                            ? strings.tr(
                                                'Quitar de favoritos',
                                                'Remove from favorites',
                                              )
                                            : strings.tr(
                                                'Agregar a favoritos',
                                                'Add to favorites',
                                              ),
                                        onPressed: () => toggleTrackFavorite(
                                          ref,
                                          track.copyWith(
                                            isFavorite: isFavorite,
                                          ),
                                        ),
                                        icon: Icon(
                                          isFavorite
                                              ? Icons.favorite_rounded
                                              : Icons.favorite_border_rounded,
                                          color: isFavorite
                                              ? tokens.favoriteColor
                                              : fgColor,
                                          size: 26,
                                        ),
                                      ),
                                    ],
                                  ),

                                  if (state.errorMessage != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      state.errorMessage!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall
                                          ?.copyWith(color: cs.error),
                                    ),
                                  ],

                                  const SizedBox(height: 8),

                                  _PlayerProgressBar(
                                    duration: state.effectiveDuration,
                                    accentColor: tokens.progressBar,
                                    textColor: fgSubtle,
                                    abStart: state.abLoopStart,
                                    abEnd: state.abLoopEnd,
                                    onSeek: (pos) => handler.seek(pos),
                                  ),

                                  const SizedBox(height: 6),

                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      IconButton(
                                        tooltip: strings.tr(
                                          'Aleatorio',
                                          'Shuffle',
                                        ),
                                        onPressed: () =>
                                            handler.toggleShuffle(),
                                        icon: Icon(
                                          Icons.shuffle_rounded,
                                          color: state.shuffleEnabled
                                              ? accentColor
                                              : fgSubtle,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: strings.tr(
                                          'Anterior',
                                          'Previous',
                                        ),
                                        iconSize: 36,
                                        color: fgColor,
                                        onPressed: state.hasPrevious
                                            ? () => handler.skipToPrevious()
                                            : null,
                                        icon: const Icon(
                                          Icons.skip_previous_rounded,
                                        ),
                                      ),
                                      SizedBox(
                                        width: 66,
                                        height: 66,
                                        child: FilledButton(
                                          style: FilledButton.styleFrom(
                                            shape: const CircleBorder(),
                                            padding: EdgeInsets.zero,
                                            backgroundColor: accentColor,
                                            foregroundColor: playButtonFg,
                                          ),
                                          onPressed: () =>
                                              handler.togglePlayPause(),
                                          child: state.isBuffering
                                              ? SizedBox(
                                                  width: 26,
                                                  height: 26,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2.5,
                                                        color: playButtonFg,
                                                      ),
                                                )
                                              : Icon(
                                                  state.isPlaying
                                                      ? Icons.pause_rounded
                                                      : Icons
                                                            .play_arrow_rounded,
                                                  size: 36,
                                                ),
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: strings.tr(
                                          'Siguiente',
                                          'Next',
                                        ),
                                        iconSize: 36,
                                        color: fgColor,
                                        onPressed: state.hasNext
                                            ? () => handler.skipToNext()
                                            : null,
                                        icon: const Icon(
                                          Icons.skip_next_rounded,
                                        ),
                                      ),
                                      IconButton(
                                        tooltip: strings.translate(
                                          state.repeatMode.label,
                                        ),
                                        onPressed: () =>
                                            handler.cycleRepeatMode(),
                                        icon: Icon(
                                          state.repeatMode ==
                                                  RepeatModeSetting.one
                                              ? Icons.repeat_one_rounded
                                              : Icons.repeat_rounded,
                                          color:
                                              state.repeatMode !=
                                                  RepeatModeSetting.off
                                              ? accentColor
                                              : fgSubtle,
                                        ),
                                      ),
                                    ],
                                  ),

                                  if (isDesktop) ...[
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          state.volume <= 0.01
                                              ? Icons.volume_off_rounded
                                              : Icons.volume_up_rounded,
                                          size: 19,
                                          color: fgSubtle,
                                        ),
                                        Expanded(
                                          child: Slider(
                                            value: state.volume,
                                            activeColor: accentColor,
                                            onChanged: (v) =>
                                                handler.setVolume(v),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],

                                  const SizedBox(height: 6),

                                  Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceAround,
                                    children: [
                                      if (prefs.showPlayerLyrics)
                                        _ToolIconButton(
                                          icon: Icons.lyrics_outlined,
                                          label: strings.tr('Letras', 'Lyrics'),
                                          color: fgSubtle,
                                          onTap: () => Navigator.of(context)
                                              .push(
                                                MaterialPageRoute<void>(
                                                  builder: (_) =>
                                                      const LyricsScreen(),
                                                ),
                                              ),
                                        ),
                                      if (prefs.showPlayerEqualizer)
                                        _ToolIconButton(
                                          icon: Icons.equalizer_rounded,
                                          label: strings.tr('Audio', 'Audio'),
                                          color:
                                              state.effects.equalizerEnabled ||
                                                  state.isAbLoopActive
                                              ? accentColor
                                              : fgSubtle,
                                          onTap: () => Navigator.of(context).push(
                                            MaterialPageRoute<void>(
                                              builder: (_) =>
                                                  const AudioAdvancedScreen(),
                                            ),
                                          ),
                                        ),
                                      if (prefs.showPlayerSleepTimer)
                                        _ToolIconButton(
                                          icon: Icons.bedtime_outlined,
                                          label: state.isSleepTimerActive
                                              ? (state.sleepTimerRemaining !=
                                                        null
                                                    ? formatDurationMs(
                                                        state
                                                            .sleepTimerRemaining!
                                                            .inMilliseconds,
                                                      )
                                                    : strings.tr(
                                                        'Activo',
                                                        'Active',
                                                      ))
                                              : strings.tr('Timer', 'Timer'),
                                          color: state.isSleepTimerActive
                                              ? accentColor
                                              : fgSubtle,
                                          onTap: () =>
                                              _showSleepTimerQuickSheet(state),
                                        ),
                                      _ToolIconButton(
                                        icon: Icons.speed_rounded,
                                        label:
                                            '${state.effects.speed.toStringAsFixed(2).replaceAll(RegExp(r'\.?0+$'), '')}x',
                                        color:
                                            (state.effects.speed - 1.0).abs() >
                                                0.01
                                            ? accentColor
                                            : fgSubtle,
                                        onTap: () => _showSpeedSheet(
                                          state.effects.speed,
                                        ),
                                      ),
                                      if (prefs.showPlayerQueue)
                                        _ToolIconButton(
                                          icon: Icons.queue_music_rounded,
                                          label: strings.tr('Cola', 'Queue'),
                                          color: fgSubtle,
                                          onTap: () => showQueueSheet(context),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          if (_touchLocked)
            Positioned.fill(
              child: Container(
                color: Colors.black.withAlpha(110),
                alignment: Alignment.bottomCenter,
                padding: const EdgeInsets.only(bottom: 42),
                child: GestureDetector(
                  onLongPress: () => setState(() => _touchLocked = false),
                  child: FilledButton.tonalIcon(
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            strings.tr(
                              'Mantén presionado el botón para desbloquear los controles.',
                              'Press and hold the button to unlock controls.',
                            ),
                          ),
                          duration: const Duration(seconds: 2),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    },
                    icon: const Icon(Icons.lock_open_rounded),
                    label: Text(
                      strings.tr(
                        'Mantén presionado para desbloquear',
                        'Press and hold to unlock',
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: _touchLocked ? null : _handleDismissDragUpdate,
      onVerticalDragEnd: _touchLocked
          ? null
          : (details) => _handleDismissDragEnd(details, viewportHeight),
      onVerticalDragCancel: _touchLocked ? null : _animateDragBackToZero,
      child: ValueListenableBuilder<double>(
        valueListenable: _dragOffsetY,
        child: playerScaffold,
        builder: (context, offsetY, child) {
          final safeHeight = viewportHeight > 0 ? viewportHeight : 800.0;
          final progress = (offsetY / safeHeight).clamp(0.0, 1.0);
          final scale = reduceMotion ? 1.0 : (1.0 - progress * 0.06);
          final radius = reduceMotion
              ? 0.0
              : (progress * 26.0).clamp(0.0, 26.0);
          final content = offsetY > 0.5
              ? Transform.translate(
                  offset: Offset(0, offsetY),
                  child: Transform.scale(
                    scale: scale,
                    alignment: Alignment.topCenter,
                    child: ClipRRect(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(radius),
                      ),
                      child: child,
                    ),
                  ),
                )
              : (child ?? const SizedBox.shrink());

          return Stack(
            fit: StackFit.expand,
            children: [
              if (offsetY > 0.5)
                IgnorePointer(
                  child: ColoredBox(
                    color: Colors.black.withAlpha(
                      ((1.0 - progress) * 140).round().clamp(0, 140),
                    ),
                  ),
                ),
              content,
            ],
          );
        },
      ),
    );
  }
}

class _PlayerProgressBar extends ConsumerStatefulWidget {
  const _PlayerProgressBar({
    required this.duration,
    required this.accentColor,
    required this.textColor,
    required this.onSeek,
    this.abStart,
    this.abEnd,
  });

  final Duration duration;
  final Color accentColor;
  final Color textColor;
  final ValueChanged<Duration> onSeek;
  final Duration? abStart;
  final Duration? abEnd;

  @override
  ConsumerState<_PlayerProgressBar> createState() => _PlayerProgressBarState();
}

class _PlayerProgressBarState extends ConsumerState<_PlayerProgressBar> {
  double? _dragMs;

  @override
  Widget build(BuildContext context) {
    final pos = ref
        .watch(playerPositionProvider)
        .maybeWhen(data: (d) => d, orElse: () => Duration.zero);
    final totalMs = widget.duration.inMilliseconds;
    final sliderMax = totalMs > 0 ? totalMs.toDouble() : 1.0;
    final currentMs = (_dragMs ?? pos.inMilliseconds.toDouble()).clamp(
      0.0,
      sliderMax,
    );
    final remainingMs = (totalMs - currentMs.round()).clamp(0, totalMs);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 3.5,
            activeTrackColor: widget.accentColor,
            inactiveTrackColor: widget.textColor.withAlpha(65),
            thumbColor: widget.accentColor,
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
            overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
          ),
          child: Slider(
            value: currentMs,
            min: 0,
            max: sliderMax,
            onChanged: totalMs > 0 ? (v) => setState(() => _dragMs = v) : null,
            onChangeEnd: totalMs > 0
                ? (v) {
                    setState(() => _dragMs = null);
                    widget.onSeek(Duration(milliseconds: v.round()));
                  }
                : null,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                formatDurationMs(currentMs.round()),
                style: TextStyle(
                  color: widget.textColor,
                  fontSize: 12,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (widget.abStart != null)
                Text(
                  widget.abEnd != null
                      ? 'A–B ${formatDurationMs(widget.abStart!.inMilliseconds)}–${formatDurationMs(widget.abEnd!.inMilliseconds)}'
                      : 'A: ${formatDurationMs(widget.abStart!.inMilliseconds)}',
                  style: TextStyle(
                    color: widget.accentColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              Text(
                '-${formatDurationMs(remainingMs)}',
                style: TextStyle(
                  color: widget.textColor,
                  fontSize: 12,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ToolIconButton extends StatelessWidget {
  const _ToolIconButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
