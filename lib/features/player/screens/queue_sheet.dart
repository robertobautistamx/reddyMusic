import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../core/database/database_provider.dart';
import '../../../shared/widgets/track_cover.dart';
import '../../library/models/library_models.dart';
import '../../personalization/providers/personalization_provider.dart';
import '../../playlists/widgets/playlist_editor_dialog.dart';

Future<void> showQueueSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (context) => const QueueSheet(),
  );
}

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
    final strings = ref.read(appStringsProvider);
    final queue = ref.read(playerStateProvider).queue;
    if (queue.isEmpty) return;

    final result = await showPlaylistEditorDialog(
      context,
      initialName: strings.tr('Cola guardada', 'Saved queue'),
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
            strings.tr(
              'Cola guardada como playlist “${result.name}” (${queue.length} pistas).',
              'Queue saved as playlist “${result.name}” (${queue.length} tracks).',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _removeSelected() async {
    if (_selectedIndices.isEmpty) return;
    final strings = ref.read(appStringsProvider);
    final count = _selectedIndices.length;
    await ref
        .read(audioHandlerProvider)
        .removeMultipleFromQueue(Set<int>.of(_selectedIndices));
    if (!mounted) return;
    setState(() {
      _selectedIndices.clear();
      _multiSelectMode = false;
    });
    _showUndoSnackBar(
      strings.tr(
        '$count canciones quitadas de la cola.',
        '$count songs removed from queue.',
      ),
    );
  }

  void _showUndoSnackBar(String message) {
    final strings = ref.read(appStringsProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          action: SnackBarAction(
            label: strings.tr('Deshacer', 'Undo'),
            onPressed: () {
              ref.read(audioHandlerProvider).undoQueueRemoval();
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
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
                              ? strings.tr(
                                  '${_selectedIndices.length} seleccionadas',
                                  '${_selectedIndices.length} selected',
                                )
                              : strings.tr(
                                  'Cola de reproducción',
                                  'Playback queue',
                                ),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          state.queue.isEmpty
                              ? strings.tr(
                                  'Sin canciones en espera',
                                  'No songs in queue',
                                )
                              : strings.tr(
                                  '$previousCount anteriores · $upcomingCount próximas · ${state.queue.length} total',
                                  '$previousCount previous · $upcomingCount up next · ${state.queue.length} total',
                                ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_multiSelectMode) ...[
                    IconButton(
                      tooltip: strings.tr(
                        'Quitar seleccionadas',
                        'Remove selected',
                      ),
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: _removeSelected,
                    ),
                    IconButton(
                      tooltip: strings.tr(
                        'Cancelar selección',
                        'Cancel selection',
                      ),
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _multiSelectMode = false;
                        _selectedIndices.clear();
                      }),
                    ),
                  ] else ...[
                    if (state.canUndoQueueRemoval)
                      IconButton(
                        tooltip: strings.tr(
                          'Deshacer última eliminación',
                          'Undo last removal',
                        ),
                        icon: const Icon(Icons.undo_rounded),
                        onPressed: () => handler.undoQueueRemoval(),
                      ),
                    if (state.queue.isNotEmpty) ...[
                      IconButton(
                        tooltip: strings.tr(
                          'Guardar cola como playlist',
                          'Save queue as playlist',
                        ),
                        icon: const Icon(Icons.playlist_add_rounded),
                        onPressed: _saveQueueAsPlaylist,
                      ),
                      IconButton(
                        tooltip: strings.tr(
                          'Seleccionar varias',
                          'Select multiple',
                        ),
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
                        label: Text(strings.tr('Limpiar', 'Clear')),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            const Divider(height: 1),

            Expanded(
              child: state.queue.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          strings.tr(
                            'Reproduce cualquier canción o usa "Agregar a la cola" para llenar tu lista.',
                            'Play any song or use "Add to queue" to fill your list.',
                          ),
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
                              '${isCurrent ? strings.tr('Ahora · ', 'Now · ') : (isPrevious ? strings.tr('Anterior · ', 'Previous · ') : '')}'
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
                                        tooltip: strings.tr(
                                          'Quitar de la cola',
                                          'Remove from queue',
                                        ),
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () async {
                                          await handler.removeFromQueue(index);
                                          if (mounted) {
                                            _showUndoSnackBar(
                                              strings.tr(
                                                '“${track.title}” quitada de la cola.',
                                                '“${track.title}” removed from queue.',
                                              ),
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
                                strings.tr(
                                  '“${track.title}” quitada de la cola.',
                                  '“${track.title}” removed from queue.',
                                ),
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
