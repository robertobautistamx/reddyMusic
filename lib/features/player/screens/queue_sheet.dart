import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../core/database/database_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../library/models/library_models.dart';
import '../../playlists/widgets/playlist_editor_dialog.dart';

/// Abre la Cola de Reproducción Avanzada (*Up Next*).
Future<void> showQueueSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const QueueSheet(),
  );
}

/// Cola de reproducción completa:
/// - Ver canción actual, anteriores y próximas.
/// - Reordenar arrastrando y soltar (`onReorderItem`).
/// - Eliminar canciones deslizando (`Dismissible`) con opción **Deshacer**.
/// - Selección múltiple para eliminar varias canciones a la vez.
/// - Guardar toda la cola actual como una nueva playlist en SQLite.
/// - Limpiar la cola.
class QueueSheet extends ConsumerStatefulWidget {
  const QueueSheet({super.key});

  @override
  ConsumerState<QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends ConsumerState<QueueSheet> {
  bool _multiSelectMode = false;
  final Set<int> _selectedIndices = <int>{};

  void _toggleSelection(int index) {
    setState(() {
      if (_selectedIndices.contains(index)) {
        _selectedIndices.remove(index);
      } else {
        _selectedIndices.add(index);
      }
      if (_selectedIndices.isEmpty) {
        _multiSelectMode = false;
      }
    });
  }

  Future<void> _saveQueueAsPlaylist() async {
    final queue = ref.read(playerStateProvider).queue;
    if (queue.isEmpty) return;

    final result = await showPlaylistEditorDialog(
      context,
      initialName: 'Cola guardada',
      isEditing: false,
    );
    if (result == null) return;

    final dao = ref.read(playlistsDaoProvider);
    final playlistId = await dao.createPlaylist(
      name: result.name,
      description: result.description,
    );
    await dao.addTracksToPlaylist(
      playlistId,
      queue.map((t) => t.id).toList(growable: false),
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Cola guardada como playlist “${result.name}” (${queue.length} pistas).',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _removeSelected() async {
    if (_selectedIndices.isEmpty) return;
    final count = _selectedIndices.length;
    await ref
        .read(audioHandlerProvider)
        .removeMultipleFromQueue(Set<int>.of(_selectedIndices));
    if (!mounted) return;
    setState(() {
      _selectedIndices.clear();
      _multiSelectMode = false;
    });
    _showUndoSnackBar('$count canciones quitadas de la cola.');
  }

  void _showUndoSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () {
              ref.read(audioHandlerProvider).undoQueueRemoval();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final state = ref.watch(playerStateProvider);
    final handler = ref.read(audioHandlerProvider);

    final previousCount = state.currentIndex > 0 ? state.currentIndex : 0;
    final upcomingCount =
        state.currentIndex >= 0 && state.currentIndex < state.queue.length
        ? state.queue.length - state.currentIndex - 1
        : 0;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Column(
          children: [
            // --- Encabezado ---
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _multiSelectMode
                              ? '${_selectedIndices.length} seleccionadas'
                              : 'Cola de reproducción',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          state.queue.isEmpty
                              ? 'Sin canciones en espera'
                              : '$previousCount anteriores · $upcomingCount próximas · ${state.queue.length} total',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_multiSelectMode) ...[
                    IconButton(
                      tooltip: 'Quitar seleccionadas',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: _removeSelected,
                    ),
                    IconButton(
                      tooltip: 'Cancelar selección',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _multiSelectMode = false;
                        _selectedIndices.clear();
                      }),
                    ),
                  ] else ...[
                    if (state.canUndoQueueRemoval)
                      IconButton(
                        tooltip: 'Deshacer última eliminación',
                        icon: const Icon(Icons.undo_rounded),
                        onPressed: () => handler.undoQueueRemoval(),
                      ),
                    if (state.queue.isNotEmpty) ...[
                      IconButton(
                        tooltip: 'Guardar cola como playlist',
                        icon: const Icon(Icons.playlist_add_rounded),
                        onPressed: _saveQueueAsPlaylist,
                      ),
                      IconButton(
                        tooltip: 'Seleccionar varias',
                        icon: const Icon(Icons.checklist_rounded),
                        onPressed: () =>
                            setState(() => _multiSelectMode = true),
                      ),
                      TextButton.icon(
                        onPressed: () async {
                          await handler.clearQueue();
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                        label: const Text('Limpiar'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const Divider(height: 1),

            // --- Lista reordenable + swipe-to-delete ---
            Expanded(
              child: state.queue.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          'Reproduce cualquier canción o usa "Agregar a la cola" para llenar tu lista.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    )
                  : ReorderableListView.builder(
                      scrollController: scrollController,
                      buildDefaultDragHandles: false,
                      padding: const EdgeInsets.only(bottom: 24),
                      itemCount: state.queue.length,
                      onReorderItem: (oldIndex, newIndex) {
                        handler.reorderQueue(oldIndex, newIndex);
                      },
                      itemBuilder: (context, index) {
                        final track = state.queue[index];
                        final isCurrent = index == state.currentIndex;
                        final isPrevious =
                            state.currentIndex >= 0 &&
                            index < state.currentIndex;
                        final isSelected = _selectedIndices.contains(index);

                        final tile = Material(
                          color: isCurrent
                              ? colorScheme.primaryContainer.withAlpha(80)
                              : Colors.transparent,
                          child: ListTile(
                            contentPadding: const EdgeInsets.fromLTRB(
                              16,
                              2,
                              8,
                              2,
                            ),
                            leading: _multiSelectMode
                                ? Checkbox(
                                    value: isSelected,
                                    onChanged: (_) => _toggleSelection(index),
                                  )
                                : Opacity(
                                    opacity: isPrevious ? 0.55 : 1.0,
                                    child: TrackCover(
                                      coverPath: track.coverPath,
                                      size: 44,
                                      borderRadius: 8,
                                    ),
                                  ),
                            title: Row(
                              children: [
                                if (isCurrent) ...[
                                  Icon(
                                    state.isPlaying
                                        ? Icons.graphic_eq_rounded
                                        : Icons.pause_rounded,
                                    size: 15,
                                    color: colorScheme.primary,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Expanded(
                                  child: Text(
                                    track.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: isCurrent
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isCurrent
                                          ? colorScheme.primary
                                          : (isPrevious
                                                ? colorScheme.onSurfaceVariant
                                                : null),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            subtitle: Text(
                              '${isCurrent ? 'Ahora · ' : (isPrevious ? 'Anterior · ' : '')}'
                              '${track.artist} · ${formatDurationMs(track.durationMs)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            trailing: _multiSelectMode
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Quitar de la cola',
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () async {
                                          await handler.removeFromQueue(index);
                                          if (mounted) {
                                            _showUndoSnackBar(
                                              '“${track.title}” quitada de la cola.',
                                            );
                                          }
                                        },
                                      ),
                                      ReorderableDragStartListener(
                                        index: index,
                                        child: const Padding(
                                          padding: EdgeInsets.all(6),
                                          child: Icon(
                                            Icons.drag_handle_rounded,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                            onTap: _multiSelectMode
                                ? () => _toggleSelection(index)
                                : () => handler.playAtIndex(index),
                            onLongPress: () {
                              setState(() {
                                _multiSelectMode = true;
                                _selectedIndices.add(index);
                              });
                            },
                          ),
                        );

                        return Dismissible(
                          key: ValueKey('queue_${track.id}_$index'),
                          direction: _multiSelectMode
                              ? DismissDirection.none
                              : DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: colorScheme.errorContainer,
                            child: Icon(
                              Icons.delete_outline_rounded,
                              color: colorScheme.onErrorContainer,
                            ),
                          ),
                          onDismissed: (_) async {
                            await handler.removeFromQueue(index);
                            if (mounted) {
                              _showUndoSnackBar(
                                '“${track.title}” quitada de la cola.',
                              );
                            }
                          },
                          child: tile,
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
