import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../personalization/models/personalization_models.dart';
import '../personalization/providers/personalization_provider.dart';

/// Hoja modal para personalizar la Pantalla de Inicio Inteligente:
/// - Reordenar las 12 secciones dinámicas mediante arrastrar y soltar.
/// - Ocultar o mostrar secciones individualmente.
/// - Cambiar estilo de tarjetas (compacto vs. amplio).
/// - Elegir pestaña inicial al abrir Reddy Music.
/// - Restaurar distribución predeterminada.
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
                      'Personalizar Inicio',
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
                    label: const Text('Restaurar'),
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
                    title: const Text('Tarjetas compactas en Inicio'),
                    subtitle: const Text(
                      'Muestra carruseles más densos para ver más música de un vistazo',
                    ),
                    value: prefs.homeCompactCards,
                    onChanged: (v) =>
                        notifier.modify((c) => c.copyWith(homeCompactCards: v)),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Pestaña al abrir la aplicación',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Inicio')),
                      ButtonSegment(value: 1, label: Text('Buscar')),
                      ButtonSegment(value: 2, label: Text('Biblioteca')),
                      ButtonSegment(value: 3, label: Text('Favoritos')),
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
                    'Orden y visibilidad de secciones',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Arrastra para cambiar el orden o desactiva las secciones que no necesites.',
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
                        title: Text(section.label),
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
