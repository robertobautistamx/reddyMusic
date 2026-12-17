import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../personalization/providers/personalization_provider.dart';
import '../models/user_profile.dart';
import '../providers/user_profile_provider.dart';
import '../services/profile_media_service.dart';
import 'user_avatar.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _busyRemove = false;

  void _showMessage(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(text), behavior: SnackBarBehavior.floating),
      );
  }

  Future<void> _openEditNameModal(UserProfile profile) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: _EditNameModal(profile: profile),
        ),
      ),
    );
    if (saved == true && mounted) {
      _showMessage(ref.read(appStringsProvider).profile.nameSaved);
    }
  }

  Future<void> _openEditMediaModal({required bool isBanner}) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: _EditProfileMediaModal(isBanner: isBanner),
        ),
      ),
    );
    if (saved == true && mounted) {
      final pStrings = ref.read(appStringsProvider).profile;
      _showMessage(isBanner ? pStrings.bannerUpdated : pStrings.avatarUpdated);
    }
  }

  Future<void> _removeAvatar() async {
    if (_busyRemove) return;
    setState(() => _busyRemove = true);
    try {
      await ref.read(userProfileProvider.notifier).removeAvatar();
      _showMessage(ref.read(appStringsProvider).profile.avatarRemoved);
    } finally {
      if (mounted) setState(() => _busyRemove = false);
    }
  }

  Future<void> _removeBanner() async {
    if (_busyRemove) return;
    setState(() => _busyRemove = true);
    try {
      await ref.read(userProfileProvider.notifier).removeBanner();
      _showMessage(ref.read(appStringsProvider).profile.bannerRemoved);
    } finally {
      if (mounted) setState(() => _busyRemove = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final t = ref.watch(appStringsProvider);
    final pStrings = t.profile;
    final profile = ref.watch(activeUserProfileProvider);
    final displayName = profile.hasName
        ? profile.trimmedName
        : pStrings.defaultUser;

    return Scaffold(
      appBar: AppBar(title: Text(pStrings.title)),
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
                                color: Colors.black.withAlpha(135),
                                shape: const CircleBorder(),
                                child: IconButton(
                                  tooltip: pStrings.bannerTooltip,
                                  onPressed: () =>
                                      _openEditMediaModal(isBanner: true),
                                  icon: const Icon(
                                    Icons.edit_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              left: 16,
                              top: 98,
                              child: Tooltip(
                                message: pStrings.avatarTooltip,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(48),
                                  onTap: () =>
                                      _openEditMediaModal(isBanner: false),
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
                        padding: const EdgeInsets.fromLTRB(16, 4, 12, 18),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    displayName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.person_outline_rounded,
                                        size: 15,
                                        color: cs.onSurfaceVariant,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          pStrings.localProfileSubtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                                color: cs.onSurfaceVariant,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: pStrings.yourName,
                              onPressed: () => _openEditNameModal(profile),
                              icon: const Icon(Icons.edit_rounded, size: 20),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                if (profile.hasAvatar || profile.hasBanner) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      if (profile.hasAvatar)
                        TextButton.icon(
                          onPressed: _busyRemove ? null : _removeAvatar,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: Text(pStrings.removeAvatarTooltip),
                        ),
                      if (profile.hasBanner)
                        TextButton.icon(
                          onPressed: _busyRemove ? null : _removeBanner,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                          ),
                          label: Text(pStrings.removeBannerTooltip),
                        ),
                    ],
                  ),
                ],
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
                        Icons.storage_rounded,
                        size: 18,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          pStrings.storageNote,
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

class _EditNameModal extends ConsumerStatefulWidget {
  const _EditNameModal({required this.profile});

  final UserProfile profile;

  @override
  ConsumerState<_EditNameModal> createState() => _EditNameModalState();
}

class _EditNameModalState extends ConsumerState<_EditNameModal> {
  late final TextEditingController _controller;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.profile.trimmedName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(userProfileProvider.notifier).setName(_controller.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar el nombre: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final t = ref.watch(appStringsProvider);
    final pStrings = t.profile;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.badge_outlined, color: cs.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  pStrings.yourName,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: _controller,
            builder: (context, value, _) {
              final previewProfile = widget.profile.copyWith(name: value.text);
              return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: cs.outlineVariant.withAlpha(75)),
                ),
                child: Row(
                  children: [
                    UserAvatar(profile: previewProfile, size: 42),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        previewProfile.hasName
                            ? previewProfile.trimmedName
                            : pStrings.defaultUser,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _controller,
            autofocus: true,
            enabled: !_saving,
            maxLength: UserProfile.maxNameLength,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _save(),
            decoration: InputDecoration(
              labelText: pStrings.nameLabel,
              hintText: pStrings.nameHint,
              prefixIcon: const Icon(Icons.person_outline_rounded),
              border: const OutlineInputBorder(),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 6),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(color: cs.error),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: Text(t.common.cancel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: _saving
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.onPrimary,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: Text(t.isEn ? 'Save changes' : 'Guardar cambios'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EditProfileMediaModal extends ConsumerStatefulWidget {
  const _EditProfileMediaModal({required this.isBanner});

  final bool isBanner;

  @override
  ConsumerState<_EditProfileMediaModal> createState() =>
      _EditProfileMediaModalState();
}

class _EditProfileMediaModalState
    extends ConsumerState<_EditProfileMediaModal> {
  Uint8List? _selectedBytes;
  double _alignX = 0.0;
  double _alignY = 0.0;
  double _zoom = 1.0;
  double _baseZoom = 1.0;
  Offset? _lastFocalPoint;
  bool _picking = false;
  bool _saving = false;
  String? _error;

  bool get _hasTransform =>
      (_zoom - 1.0).abs() > 0.01 ||
      _alignX.abs() > 0.01 ||
      _alignY.abs() > 0.01;

  void _resetFraming() {
    setState(() {
      _alignX = 0.0;
      _alignY = 0.0;
      _zoom = 1.0;
    });
  }

  void _onScaleStart(ScaleStartDetails details) {
    if (_saving || _selectedBytes == null) return;
    _baseZoom = _zoom;
    _lastFocalPoint = details.focalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details, double boxSize) {
    if (_saving || _selectedBytes == null) return;
    final prev = _lastFocalPoint;
    _lastFocalPoint = details.focalPoint;
    final delta = prev == null ? Offset.zero : (details.focalPoint - prev);
    final divisor = (boxSize * 0.55).clamp(60.0, 260.0);

    setState(() {
      if ((details.scale - 1.0).abs() > 0.005) {
        _zoom = (_baseZoom * details.scale).clamp(1.0, 2.5);
      }
      _alignX = (_alignX - (delta.dx / divisor)).clamp(-1.0, 1.0);
      _alignY = (_alignY - (delta.dy / divisor)).clamp(-1.0, 1.0);
    });
  }

  Future<void> _pickImage() async {
    if (_picking || _saving) return;
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final bytes = await ProfileMediaService.pickImageBytes(
        widget.isBanner ? 'Elegir banner de perfil' : 'Elegir foto de perfil',
      );
      if (mounted && bytes != null) {
        setState(() {
          _selectedBytes = bytes;
          _alignX = 0.0;
          _alignY = 0.0;
          _zoom = 1.0;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = '$e');
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    final bytes = _selectedBytes;
    if (bytes == null || _saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final notifier = ref.read(userProfileProvider.notifier);
      if (widget.isBanner) {
        await notifier.saveBannerFromBytes(
          bytes,
          alignmentX: _alignX,
          alignmentY: _alignY,
          zoom: _zoom,
        );
      } else {
        await notifier.saveAvatarFromBytes(
          bytes,
          alignmentX: _alignX,
          alignmentY: _alignY,
          zoom: _zoom,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'No se pudo guardar la imagen: $e';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final t = ref.watch(appStringsProvider);
    final pStrings = t.profile;
    final bytes = _selectedBytes;

    final title = widget.isBanner ? pStrings.bannerTitle : pStrings.avatarTitle;
    final saveLabel = widget.isBanner
        ? (t.isEn ? 'Save banner' : 'Guardar banner')
        : (t.isEn ? 'Save photo' : 'Guardar foto');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                widget.isBanner
                    ? Icons.wallpaper_rounded
                    : Icons.account_circle_rounded,
                color: cs.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Center(
            child: widget.isBanner
                ? AspectRatio(
                    aspectRatio: 8 / 3,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: _buildPreviewSurface(cs, bytes, 280),
                    ),
                  )
                : SizedBox(
                    width: 184,
                    height: 184,
                    child: ClipOval(
                      child: _buildPreviewSurface(cs, bytes, 184),
                    ),
                  ),
          ),
          if (bytes != null) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.open_with_rounded,
                  size: 14,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    t.isEn
                        ? 'Drag or pinch image to adjust'
                        : 'Arrastra o pellizca la imagen para encuadrar',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: (_picking || _saving) ? null : _pickImage,
                icon: _picking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.photo_library_outlined, size: 18),
                label: Text(
                  bytes == null
                      ? (t.isEn ? 'Select image' : 'Seleccionar imagen')
                      : (t.isEn ? 'Choose another' : 'Cambiar imagen'),
                ),
              ),
              if (bytes != null && _hasTransform)
                TextButton.icon(
                  onPressed: _saving ? null : _resetFraming,
                  icon: const Icon(Icons.center_focus_strong_rounded, size: 18),
                  label: Text(t.isEn ? 'Center' : 'Centrar'),
                ),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(color: cs.error),
            ),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _saving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: Text(t.common.cancel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  onPressed: (bytes == null || _saving) ? null : _save,
                  icon: _saving
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: cs.onPrimary,
                          ),
                        )
                      : const Icon(Icons.check_rounded, size: 18),
                  label: Text(saveLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPreviewSurface(
    ColorScheme cs,
    Uint8List? bytes,
    double boxSize,
  ) {
    if (bytes == null) {
      return Container(
        color: cs.surfaceContainerHighest,
        alignment: Alignment.center,
        child: Icon(
          widget.isBanner
              ? Icons.wallpaper_rounded
              : Icons.account_circle_rounded,
          size: 46,
          color: cs.onSurfaceVariant,
        ),
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onScaleStart: _onScaleStart,
      onScaleUpdate: (d) => _onScaleUpdate(d, boxSize),
      child: ColoredBox(
        color: Colors.black,
        child: Transform.scale(
          scale: _zoom,
          child: Image.memory(
            bytes,
            fit: BoxFit.cover,
            alignment: Alignment(_alignX, _alignY),
            width: double.infinity,
            height: double.infinity,
            gaplessPlayback: true,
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
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => fallback(),
    );
  }
}
