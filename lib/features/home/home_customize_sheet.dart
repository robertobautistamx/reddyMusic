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
                  TextButton.icon(
                    onPressed: () {
                      notifier.modify(
                        (c) => c.copyWith(
                          homeSectionOrder: HomeSectionId.values,
                          hiddenHomeSections: const {},
                          homeCompactCards: false,
                          initialTabIndex: 0,
                        ),
                      );
                    },
                    icon: const Icon(Icons.restore_rounded, size: 18),
                    label: Text(strings.tr('Restaurar', 'Restore')),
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
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      strings.tr(
                        'Tarjetas compactas en Inicio',
                        'Compact cards on Home',
                      ),
                    ),
                    subtitle: Text(
                      strings.tr(
                        'Muestra carruseles más densos para ver más música de un vistazo',
                        'Shows denser carousels to see more music at a glance',
                      ),
                    ),
                    value: prefs.homeCompactCards,
                    onChanged: (v) =>
                        notifier.modify((c) => c.copyWith(homeCompactCards: v)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    strings.tr('Pestaña al abrir la aplicación', 'Startup tab'),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: [
                      ButtonSegment(
                        value: 0,
                        label: Text(strings.tr('Inicio', 'Home')),
                      ),
                      ButtonSegment(
                        value: 1,
                        label: Text(strings.tr('Buscar', 'Search')),
                      ),
                      ButtonSegment(
                        value: 2,
                        label: Text(strings.tr('Biblioteca', 'Library')),
                      ),
                      ButtonSegment(
                        value: 3,
                        label: Text(strings.tr('Favoritos', 'Favorites')),
                      ),
                    ],
                    selected: {prefs.initialTabIndex.clamp(0, 3)},
                    onSelectionChanged: (sel) {
                      notifier.modify(
                        (c) => c.copyWith(initialTabIndex: sel.first),
                      );
                    },
                  ),
                  const SizedBox(height: 18),
                  Text(
                    strings.tr(
                      'Orden y visibilidad de secciones',
                      'Section order & visibility',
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
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
