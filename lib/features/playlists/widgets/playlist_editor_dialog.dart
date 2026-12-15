import 'package:flutter/material.dart';

/// Resultado devuelto por [showPlaylistEditorDialog].
class PlaylistFormResult {
  const PlaylistFormResult({required this.name, required this.description});

  final String name;
  final String description;
}

/// Abre un diálogo reutilizable para crear o editar nombre/descripción de una playlist.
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

class _PlaylistEditorDialog extends StatefulWidget {
  const _PlaylistEditorDialog({
    required this.initialName,
    required this.initialDescription,
    required this.isEditing,
  });

  final String initialName;
  final String initialDescription;
  final bool isEditing;

  @override
  State<_PlaylistEditorDialog> createState() => _PlaylistEditorDialogState();
}

class _PlaylistEditorDialogState extends State<_PlaylistEditorDialog> {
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
    return AlertDialog(
      title: Text(widget.isEditing ? 'Editar playlist' : 'Nueva playlist'),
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
                decoration: const InputDecoration(
                  labelText: 'Nombre',
                  hintText: 'Ej. Para programar de noche',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Escribe un nombre para la playlist.';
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
                decoration: const InputDecoration(
                  labelText: 'Descripción (opcional)',
                  hintText: 'Añade una breve nota o estado de ánimo...',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.isEditing ? 'Guardar' : 'Crear'),
        ),
      ],
    );
  }
}

/// Diálogo de confirmación antes de eliminar permanentemente una playlist.
Future<bool> showDeletePlaylistDialog(
  BuildContext context, {
  required String playlistName,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Eliminar playlist'),
      content: Text(
        '¿Seguro que deseas eliminar “$playlistName”? Tus archivos de música '
        'locales no se borrarán.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.error,
            foregroundColor: Theme.of(context).colorScheme.onError,
          ),
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Eliminar'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
