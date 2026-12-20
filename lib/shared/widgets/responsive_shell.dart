import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/audio/player_provider.dart';
import '../../features/favorites/favorites_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/library/screens/library_section_screen.dart';
import '../../features/library/providers/library_providers.dart';
import '../../features/personalization/models/personalization_models.dart';
import '../../features/personalization/personalization_screen.dart';
import '../../features/personalization/providers/personalization_provider.dart';
import '../../features/player/widgets/desktop_keyboard_shortcuts.dart';
import '../../features/player/widgets/mini_player.dart';
import '../../features/playlists/playlists_screen.dart';
import '../../features/premium/premium_screen.dart';
import '../../features/search/search_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../../features/wrapped/wrapped_screen.dart';

const double kDesktopBreakpoint = 720;
const double kExpandedRailBreakpoint = 1020;

class ResponsiveShell extends ConsumerStatefulWidget {
  const ResponsiveShell({super.key});

  @override
  ConsumerState<ResponsiveShell> createState() => _ResponsiveShellState();
}

class _ResponsiveShellState extends ConsumerState<ResponsiveShell> {
  static const MethodChannel _widgetChannel = MethodChannel(
    'com.reddy.music/home_widget',
  );

  int _selectedIndex = 0;
  bool _initializedTab = false;
  final ValueNotifier<int> _scrollTopTick = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _checkAndroidLaunchShortcut();
  }

  @override
  void dispose() {
    _scrollTopTick.dispose();
    super.dispose();
  }

  Future<void> _checkAndroidLaunchShortcut() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      final shortcut = await _widgetChannel.invokeMethod<String>(
        'getLaunchShortcut',
      );
      if (!mounted || shortcut == null || shortcut.isEmpty) return;
      switch (shortcut) {
        case 'search':
          setState(() {
            _selectedIndex = 1;
            _initializedTab = true;
          });
        case 'favorites':
          setState(() {
            _selectedIndex = 3;
            _initializedTab = true;
          });
        case 'shuffle':
          final tracks = await ref.read(allActiveTracksProvider.future);
          if (tracks.isNotEmpty) {
            final shuffled = List.of(tracks)..shuffle();
            await ref.read(audioHandlerProvider).playQueue(shuffled);
          }
      }
    } catch (_) {}
  }

  void _openSettings() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const SettingsScreen()));
  }

  void _openPersonalization() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PersonalizationScreen()),
    );
  }

  void _openPremium() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PremiumScreen()));
  }

  void _openPlaylists() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const PlaylistsScreen()));
  }

  void _openStats() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const WrappedScreen()));
  }

  void _openSearch() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SearchScreen(
          onNavigateLibraryTab: _openLibraryAtTab,
          onNavigateFavorites: _openFavorites,
          onOpenSettings: _openSettings,
        ),
      ),
    );
  }

  void _openFavorites() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FavoritesScreen(
          onOpenSettings: _openSettings,
          onOpenPersonalization: _openPersonalization,
        ),
      ),
    );
  }

  void _openLibraryAtTab(int tabIndex) {
    final target = switch (tabIndex) {
      0 => 1,
      1 => 3,
      2 => 2,
      _ => 1,
    };
    setState(() {
      _selectedIndex = target;
    });
  }

  void _onDestinationSelected(int index) {
    if (index == _selectedIndex) {
      _scrollTopTick.value++;
      return;
    }
    setState(() {
      _selectedIndex = index;
      _initializedTab = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(activePersonalizationProvider);
    final strings = ref.watch(appStringsProvider);
    final currentCoverPath = ref.watch(
      playerStateProvider.select((s) => s.currentTrack?.coverPath),
    );

    if (!_initializedTab) {
      _selectedIndex = prefs.initialTabIndex.clamp(0, 4);
      _initializedTab = true;
    }

    final destinations = <_NavItem>[
      _NavItem(
        label: strings.navHome,
        icon: LucideIcons.house,
        selectedIcon: LucideIcons.house,
      ),
      if (prefs.showSongsTab)
        _NavItem(
          label: strings.tr('Canciones', 'Songs'),
          icon: LucideIcons.music,
          selectedIcon: LucideIcons.music,
        ),
      if (prefs.showArtistsTab)
        _NavItem(
          label: strings.tr('Artistas', 'Artists'),
          icon: LucideIcons.userRound,
          selectedIcon: LucideIcons.userRound,
        ),
      if (prefs.showAlbumsTab)
        _NavItem(
          label: strings.tr('Álbumes', 'Albums'),
          icon: LucideIcons.disc3,
          selectedIcon: LucideIcons.disc3,
        ),
      if (prefs.showPlaylistsTab)
        _NavItem(
          label: strings.navPlaylists,
          icon: LucideIcons.listMusic,
          selectedIcon: LucideIcons.listMusic,
        ),
    ];

    final pages = <Widget>[
      HomeScreen(
        onOpenSettings: _openSettings,
        onOpenPersonalization: _openPersonalization,
        onOpenPremium: _openPremium,
        onOpenPlaylists: _openPlaylists,
        onOpenStats: _openStats,
        onOpenLibrary: () {
          if (destinations.length > 1) {
            _onDestinationSelected(1);
          } else {
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => LibrarySectionScreen(
                  kind: LibrarySectionKind.tracks,
                  onOpenSearch: _openSearch,
                ),
              ),
            );
          }
        },
      ),
      if (prefs.showSongsTab)
        LibrarySectionScreen(
          kind: LibrarySectionKind.tracks,
          onOpenSearch: _openSearch,
          scrollToTopListenable: _scrollTopTick,
        ),
      if (prefs.showArtistsTab)
        LibrarySectionScreen(
          kind: LibrarySectionKind.artists,
          onOpenSearch: _openSearch,
          scrollToTopListenable: _scrollTopTick,
        ),
      if (prefs.showAlbumsTab)
        LibrarySectionScreen(
          kind: LibrarySectionKind.albums,
          onOpenSearch: _openSearch,
          scrollToTopListenable: _scrollTopTick,
        ),
      if (prefs.showPlaylistsTab) const PlaylistsScreen(),
    ];

    if (_selectedIndex >= pages.length) {
      _selectedIndex = 0;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktopLayout = constraints.maxWidth >= kDesktopBreakpoint;
        final isExtendedRail = constraints.maxWidth >= kExpandedRailBreakpoint;

        final showCoverBackdrop =
            currentCoverPath != null &&
            currentCoverPath.isNotEmpty &&
            prefs.playerBlurBackground &&
            !prefs.reduceHeavyEffects &&
            prefs.themePreset != ThemePresetId.amoled;
        final content = Stack(
          fit: StackFit.expand,
          children: [
            if (showCoverBackdrop)
              IgnorePointer(
                child: RepaintBoundary(
                  child: Opacity(
                    opacity: 0.14,
                    child: ImageFiltered(
                      imageFilter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
                      child: Image.file(
                        File(currentCoverPath),
                        fit: BoxFit.cover,
                        cacheWidth: 96,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
              ),
            IndexedStack(index: _selectedIndex, children: pages),
          ],
        );

        if (isDesktopLayout) {
          return DesktopKeyboardShortcuts(
            child: Scaffold(
              body: Column(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        NavigationRail(
                          selectedIndex: _selectedIndex,
                          onDestinationSelected: _onDestinationSelected,
                          extended: isExtendedRail,
                          minWidth: 76,
                          minExtendedWidth: 220,
                          labelType: isExtendedRail
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          leading: _BrandHeader(extended: isExtendedRail),
                          trailing: Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: strings.playlists,
                                      icon: const Icon(
                                        Icons.queue_music_outlined,
                                      ),
                                      onPressed: _openPlaylists,
                                    ),
                                    IconButton(
                                      tooltip: strings.stats,
                                      icon: const Icon(Icons.insights_outlined),
                                      onPressed: _openStats,
                                    ),
                                    IconButton(
                                      tooltip: strings.personalization,
                                      icon: const Icon(Icons.palette_outlined),
                                      onPressed: _openPersonalization,
                                    ),
                                    IconButton(
                                      tooltip: strings.settings,
                                      icon: const Icon(Icons.settings_outlined),
                                      onPressed: _openSettings,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          destinations: [
                            for (final item in destinations)
                              NavigationRailDestination(
                                icon: Icon(item.icon),
                                selectedIcon: Icon(item.selectedIcon),
                                label: Text(item.label),
                              ),
                          ],
                        ),
                        const VerticalDivider(width: 1, thickness: 1),
                        Expanded(child: content),
                      ],
                    ),
                  ),
                  const MiniPlayer(),
                ],
              ),
            ),
          );
        }

        return DesktopKeyboardShortcuts(
          child: Scaffold(
            body: content,
            bottomNavigationBar: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MiniPlayer(),
                NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _onDestinationSelected,
                  destinations: [
                    for (final item in destinations)
                      NavigationDestination(
                        icon: Icon(item.icon),
                        selectedIcon: Icon(item.selectedIcon),
                        label: item.label,
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(extended ? 16 : 8, 16, 16, 20),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colorScheme.primary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.graphic_eq_rounded,
              color: colorScheme.onPrimary,
              size: 22,
            ),
          ),
          if (extended) ...[
            const SizedBox(width: 12),
            Text(
              'Reddy Music',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
