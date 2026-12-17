import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../personalization/providers/personalization_provider.dart';

class PlaylistFormResult {
  const PlaylistFormResult({required this.name, required this.description});

  final String name;
  final String description;
}

Future<PlaylistFormResult?> showPlaylistEditorDialog(
  BuildContext context, {
  String? initialName,
  String? initialDescription,
  required bool isEditing,
}) {
  return showDialog<PlaylistFormResult>(
    context: context,
    builder: (_) => _PlaylistEditorDialog(
      initialName: initialName ?? '',
      initialDescription: initialDescription ?? '',
      isEditing: isEditing,
    ),
  );
}

class _PlaylistEditorDialog extends ConsumerStatefulWidget {
  const _PlaylistEditorDialog({
    required this.initialName,
    required this.initialDescription,
    required this.isEditing,
  });

  final String initialName;
  final String initialDescription;
  final bool isEditing;

  @override
  ConsumerState<_PlaylistEditorDialog> createState() =>
      _PlaylistEditorDialogState();
}

class _PlaylistEditorDialogState extends ConsumerState<_PlaylistEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _descriptionController = TextEditingController(
      text: widget.initialDescription,
    );
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      PlaylistFormResult(
        name: _nameController.text.trim(),
        description: _descriptionController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    return AlertDialog(
      title: Text(
        widget.isEditing
            ? strings.tr('Editar playlist', 'Edit playlist')
            : strings.tr('Nueva playlist', 'New playlist'),
      ),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                autofocus: true,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: strings.tr('Nombre', 'Name'),
                  hintText: strings.tr(
                    'Ej. Para programar de noche',
                    'e.g. Late night coding',
                  ),
                  border: const OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return strings.tr(
                      'Escribe un nombre para la playlist.',
                      'Enter a name for the playlist.',
                    );
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                minLines: 2,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: strings.tr(
                    'Descripción (opcional)',
                    'Description (optional)',
                  ),
                  hintText: strings.tr(
                    'Añade una breve nota o estado de ánimo...',
                    'Add a short note or mood...',
                  ),
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.tr('Cancelar', 'Cancel')),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(
            widget.isEditing
                ? strings.tr('Guardar', 'Save')
                : strings.tr('Crear', 'Create'),
          ),
        ),
      ],
    );
  }
}

Future<bool> showDeletePlaylistDialog(
  BuildContext context, {
  required String playlistName,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => Consumer(
      builder: (context, ref, _) {
        final strings = ref.watch(appStringsProvider);
        return AlertDialog(
          title: Text(strings.tr('Eliminar playlist', 'Delete playlist')),
          content: Text(
            strings.tr(
              '¿Seguro que deseas eliminar “$playlistName”? Tus archivos de música locales no se borrarán.',
              'Are you sure you want to delete “$playlistName”? Your local music files will not be deleted.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(strings.tr('Cancelar', 'Cancel')),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.error,
                foregroundColor: Theme.of(context).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(strings.tr('Eliminar', 'Delete')),
            ),
          ],
        );
      },
    ),
  );
  return confirmed ?? false;
}
