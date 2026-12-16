import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../personalization/providers/personalization_provider.dart';
import '../models/user_profile.dart';
import '../providers/user_profile_provider.dart';
import 'user_avatar.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  late final TextEditingController _nameController;
  bool _syncedInitial = false;
  bool _busyMedia = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _saveName() async {
    await ref.read(userProfileProvider.notifier).setName(_nameController.text);
    FocusManager.instance.primaryFocus?.unfocus();
    _showMessage('Nombre guardado.');
  }

  Future<void> _pickAvatar() async {
    if (_busyMedia) return;
    setState(() => _busyMedia = true);
    try {
      final changed = await ref
          .read(userProfileProvider.notifier)
          .pickAndUpdateAvatar();
      if (changed) _showMessage('Foto de perfil actualizada.');
    } catch (e) {
      _showMessage('No se pudo actualizar la foto: $e');
    } finally {
      if (mounted) setState(() => _busyMedia = false);
    }
  }

  Future<void> _removeAvatar() async {
    if (_busyMedia) return;
    setState(() => _busyMedia = true);
    try {
      await ref.read(userProfileProvider.notifier).removeAvatar();
      _showMessage('Foto de perfil eliminada.');
    } finally {
      if (mounted) setState(() => _busyMedia = false);
    }
  }

  Future<void> _pickBanner() async {
    if (_busyMedia) return;
    setState(() => _busyMedia = true);
    try {
      final changed = await ref
          .read(userProfileProvider.notifier)
          .pickAndUpdateBanner();
      if (changed) _showMessage('Banner actualizado.');
    } catch (e) {
      _showMessage('No se pudo actualizar el banner: $e');
    } finally {
      if (mounted) setState(() => _busyMedia = false);
    }
  }

  Future<void> _removeBanner() async {
    if (_busyMedia) return;
    setState(() => _busyMedia = true);
    try {
      await ref.read(userProfileProvider.notifier).removeBanner();
      _showMessage('Banner eliminado.');
    } finally {
      if (mounted) setState(() => _busyMedia = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final profileAsync = ref.watch(userProfileProvider);
    final profile = profileAsync.asData?.value ?? UserProfile.empty;
    final strings = ref.watch(appStringsProvider);

    if (!_syncedInitial && profileAsync.hasValue) {
      _syncedInitial = true;
      _nameController.text = profile.trimmedName;
    }

    final liveGreeting = strings.greetingForHour(
      DateTime.now().hour,
      name: _nameController.text.isEmpty ? profile.name : _nameController.text,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Mi perfil')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 186,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              height: 142,
                              child: _ProfileBannerBox(
                                bannerPath: profile.bannerPath,
                              ),
                            ),
                            Positioned(
                              top: 10,
                              right: 10,
                              child: Material(
                                color: Colors.black.withAlpha(130),
                                shape: const CircleBorder(),
                                child: IconButton(
                                  tooltip: 'Cambiar banner',
                                  onPressed: _busyMedia ? null : _pickBanner,
                                  icon: const Icon(
                                    Icons.photo_camera_outlined,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 16,
                              top: 98,
                              child: Tooltip(
                                message: 'Cambiar foto de perfil',
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(48),
                                  onTap: _busyMedia ? null : _pickAvatar,
                                  child: Stack(
                                    children: [
                                      UserAvatar(
                                        profile: profile,
                                        size: 86,
                                        borderColor: cs.surfaceContainerLow,
                                        borderWidth: 4,
                                      ),
                                      Positioned(
                                        right: 2,
                                        bottom: 2,
                                        child: Container(
                                          width: 26,
                                          height: 26,
                                          decoration: BoxDecoration(
                                            color: cs.primary,
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: cs.surfaceContainerLow,
                                              width: 2,
                                            ),
                                          ),
                                          child: Icon(
                                            Icons.edit_rounded,
                                            size: 14,
                                            color: cs.onPrimary,
                                          ),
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
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              profile.hasName
                                  ? profile.trimmedName
                                  : 'Tu nombre en Reddy Music',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: cs.primaryContainer.withAlpha(130),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.wb_sunny_outlined,
                                    size: 16,
                                    color: cs.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      'En Inicio: $liveGreeting',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            color: cs.onSurface,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Saludo personalizado',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Se mostrará en la pantalla de Inicio según la hora del día (Buen día, Buenas tardes o Buenas noches).',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _nameController,
                          maxLength: UserProfile.maxNameLength,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onChanged: (_) => setState(() {}),
                          onSubmitted: (_) => _saveName(),
                          decoration: const InputDecoration(
                            labelText: 'Tu nombre o apodo',
                            hintText: 'Ej. Roberto',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            onPressed: _saveName,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: const Text('Guardar nombre'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      ListTile(
                        minTileHeight: 64,
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: cs.primaryContainer.withAlpha(140),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Icons.account_circle_outlined,
                            color: cs.primary,
                          ),
                        ),
                        title: const Text(
                          'Foto de perfil',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: const Text(
                          'Recorte automático 1:1 · 320×320 px',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (profile.hasAvatar)
                              IconButton(
                                tooltip: 'Quitar foto de perfil',
                                onPressed: _busyMedia ? null : _removeAvatar,
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                            FilledButton.tonal(
                              onPressed: _busyMedia ? null : _pickAvatar,
                              child: Text(
                                profile.hasAvatar ? 'Cambiar' : 'Elegir',
                              ),
                            ),
                          ],
                        ),
                      ),
                      Divider(
                        height: 1,
                        indent: 70,
                        endIndent: 16,
                        color: cs.outlineVariant.withAlpha(80),
                      ),
                      ListTile(
                        minTileHeight: 64,
                        leading: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: cs.primaryContainer.withAlpha(140),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            Icons.panorama_outlined,
                            color: cs.primary,
                          ),
                        ),
                        title: const Text(
                          'Banner de perfil',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: const Text(
                          'Recorte automático 8:3 · 960×360 px',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (profile.hasBanner)
                              IconButton(
                                tooltip: 'Quitar banner',
                                onPressed: _busyMedia ? null : _removeBanner,
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                            FilledButton.tonal(
                              onPressed: _busyMedia ? null : _pickBanner,
                              child: Text(
                                profile.hasBanner ? 'Cambiar' : 'Elegir',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: cs.outlineVariant.withAlpha(70)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.sd_storage_outlined,
                        size: 18,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Tus imágenes se optimizan localmente (menos de 300 KB en total) y al cambiarlas se borra el archivo anterior para no desperdiciar espacio.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileBannerBox extends StatelessWidget {
  const _ProfileBannerBox({required this.bannerPath});

  final String? bannerPath;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;

    Widget fallback() {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              cs.primary.withAlpha(165),
              cs.primaryContainer.withAlpha(190),
              cs.surfaceContainerHighest,
            ],
          ),
        ),
      );
    }

    final path = bannerPath;
    if (path == null || path.isEmpty) return fallback();

    return Image.file(
      File(path),
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: 960,
      errorBuilder: (_, _, _) => fallback(),
    );
  }
}
