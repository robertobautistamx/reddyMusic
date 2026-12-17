import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/player_provider.dart';
import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../library/providers/library_providers.dart';
import '../library/widgets/adaptive_tracks_view.dart';
import '../personalization/models/personalization_models.dart';
import '../personalization/providers/personalization_provider.dart';

class FavoritesScreen extends ConsumerStatefulWidget {
  const FavoritesScreen({
    super.key,
    required this.onOpenSettings,
    required this.onOpenPersonalization,
  });

  final VoidCallback onOpenSettings;
  final VoidCallback onOpenPersonalization;

  @override
  ConsumerState<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends ConsumerState<FavoritesScreen> {
  String _filter = '';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tokens = ReddyColorTokens.of(context);
    final strings = ref.watch(appStringsProvider);
    final personalization = ref.watch(activePersonalizationProvider);
    final viewConfig = personalization.viewForSection(
      LibrarySectionKey.favorites,
    );
    final favoritesAsync = ref.watch(allFavoritesTracksProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.navFavorites),
        actions: [
          IconButton(
            tooltip: viewConfig.style.isGridLike
                ? strings.tr('Cambiar a lista', 'Switch to list')
                : strings.tr('Cambiar a cuadrícula', 'Switch to grid'),
            icon: Icon(
              viewConfig.style.isGridLike
                  ? Icons.view_list_rounded
                  : Icons.grid_view_rounded,
            ),
            onPressed: () => ref
                .read(personalizationProvider.notifier)
                .toggleSectionListGrid(LibrarySectionKey.favorites),
          ),
          IconButton(
            tooltip: strings.personalization,
            icon: const Icon(Icons.palette_outlined),
            onPressed: widget.onOpenPersonalization,
          ),
          IconButton(
            tooltip: strings.settings,
            icon: const Icon(Icons.settings_outlined),
            onPressed: widget.onOpenSettings,
          ),
        ],
      ),
      body: favoritesAsync.when(
        loading: () => Center(
          child: Text(
            strings.tr('Cargando favoritos...', 'Loading favorites...'),
          ),
        ),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (allFavorites) {
          final filtered = _filter.trim().isEmpty
              ? allFavorites
              : allFavorites.where((t) {
                  final q = _filter.toLowerCase();
                  return t.title.toLowerCase().contains(q) ||
                      t.artist.toLowerCase().contains(q) ||
                      t.album.toLowerCase().contains(q);
                }).toList();

          if (allFavorites.isEmpty) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.favorite_border_rounded,
                        size: 52,
                        color: tokens.favoriteColor,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        strings.tr(
                          'Aún no tienes canciones favoritas',
                          'You have no favorite songs yet',
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.tr(
                          'Toca el corazón en cualquier canción o haz doble toque sobre la portada del reproductor para guardarla aquí.',
                          'Tap the heart on any song or double-tap the player cover art to save it here.',
                        ),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: Row(
                  children: [
                    FilledButton.icon(
                      onPressed: () =>
                          ref.read(audioHandlerProvider).playQueue(filtered),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(strings.playAll),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: () {
                        final shuffled = List<Track>.of(filtered)..shuffle();
                        ref.read(audioHandlerProvider).playQueue(shuffled);
                      },
                      icon: const Icon(Icons.shuffle_rounded),
                      label: Text(strings.shuffle),
                    ),
                    const Spacer(),
                    Text(
                      '${allFavorites.length}',
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: cs.onSurfaceVariant,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              if (allFavorites.length >= 6)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: TextField(
                    onChanged: (v) => setState(() => _filter = v),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: strings.tr(
                        'Filtrar tus favoritas...',
                        'Filter your favorites...',
                      ),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      filled: true,
                      fillColor: cs.surfaceContainerHigh,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: AdaptiveTracksView(
                  tracks: filtered,
                  sectionKey: LibrarySectionKey.favorites,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
