import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../personalization/models/personalization_models.dart';
import '../personalization/providers/personalization_provider.dart';

Future<void> showHomeCustomizeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _HomeCustomizeSheet(),
  );
}

class _HomeCustomizeSheet extends ConsumerWidget {
  const _HomeCustomizeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final prefs = ref.watch(activePersonalizationProvider);
    final notifier = ref.read(personalizationProvider.notifier);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      strings.tr('Personalizar Inicio', 'Customize Home'),
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                children: [
                  Text(
                    strings.tr(
                      'Secciones en Inicio',
                      'Sections on Home',
                    ),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.tr(
                      'Arrastra para cambiar el orden o desactiva las secciones que no necesites.',
                      'Drag to reorder or disable sections you do not need.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ReorderableListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    buildDefaultDragHandles: false,
                    itemCount: prefs.homeSectionOrder.length,
                    onReorderItem: (oldIndex, newIndex) {
                      final nextOrder = List<HomeSectionId>.of(
                        prefs.homeSectionOrder,
                      );
                      final moved = nextOrder.removeAt(oldIndex);
                      nextOrder.insert(newIndex, moved);
                      notifier.modify(
                        (c) => c.copyWith(homeSectionOrder: nextOrder),
                      );
                    },
                    itemBuilder: (context, index) {
                      final section = prefs.homeSectionOrder[index];
                      final isVisible = !prefs.hiddenHomeSections.contains(
                        section,
                      );
                      return ListTile(
                        key: ValueKey('home_sec_${section.name}'),
                        contentPadding: EdgeInsets.zero,
                        leading: Checkbox(
                          value: isVisible,
                          onChanged: (checked) {
                            final hidden = Set<HomeSectionId>.of(
                              prefs.hiddenHomeSections,
                            );
                            if (checked ?? true) {
                              hidden.remove(section);
                            } else {
                              hidden.add(section);
                            }
                            notifier.modify(
                              (c) => c.copyWith(hiddenHomeSections: hidden),
                            );
                          },
                        ),
                        title: Text(strings.translate(section.label)),
                        trailing: ReorderableDragStartListener(
                          index: index,
                          child: const Padding(
                            padding: EdgeInsets.all(8),
                            child: Icon(Icons.drag_handle_rounded),
                          ),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 28),
                  Text(
                    strings.tr(
                      'Controles al reproducir',
                      'Now playing controls',
                    ),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.tr(
                      'Elige qué opciones se muestran en la pantalla de reproducción.',
                      'Choose which options appear on the player screen.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.tune_rounded),
                    title: Text(strings.tr('Audio', 'Audio')),
                    value: prefs.showPlayerEqualizer,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(showPlayerEqualizer: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.queue_music_rounded),
                    title: Text(strings.tr('Cola', 'Queue')),
                    value: prefs.showPlayerQueue,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(showPlayerQueue: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.directions_car_outlined),
                    title: Text(strings.tr('Modo conducción', 'Driving mode')),
                    value: prefs.showPlayerDrivingMode,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(showPlayerDrivingMode: v),
                    ),
                  ),
                  const Divider(height: 28),
                  Text(
                    strings.tr(
                      'Pestañas de la barra inferior',
                      'Bottom navigation tabs',
                    ),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    strings.tr(
                      'Elige qué apartados mostrar en la barra inferior.',
                      'Choose which sections to show in the bottom bar.',
                    ),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.tr('Canciones', 'Songs')),
                    value: prefs.showSongsTab,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(showSongsTab: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.tr('Artistas', 'Artists')),
                    value: prefs.showArtistsTab,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(showArtistsTab: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.tr('Álbumes', 'Albums')),
                    value: prefs.showAlbumsTab,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(showAlbumsTab: v),
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.navPlaylists),
                    value: prefs.showPlaylistsTab,
                    onChanged: (v) => notifier.modify(
                      (c) => c.copyWith(showPlaylistsTab: v),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
