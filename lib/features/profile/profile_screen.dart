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
    _showMessage(ref.read(appStringsProvider).profile.nameSaved);
  }

  Future<void> _pickAvatar() async {
    if (_busyMedia) return;
    setState(() => _busyMedia = true);
    try {
      final changed = await ref
          .read(userProfileProvider.notifier)
          .pickAndUpdateAvatar();
      if (changed) {
        _showMessage(ref.read(appStringsProvider).profile.avatarUpdated);
      }
    } catch (e) {
      _showMessage('$e');
    } finally {
      if (mounted) setState(() => _busyMedia = false);
    }
  }

  Future<void> _removeAvatar() async {
    if (_busyMedia) return;
    setState(() => _busyMedia = true);
    try {
      await ref.read(userProfileProvider.notifier).removeAvatar();
      _showMessage(ref.read(appStringsProvider).profile.avatarRemoved);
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
      if (changed) {
        _showMessage(ref.read(appStringsProvider).profile.bannerUpdated);
      }
    } catch (e) {
      _showMessage('$e');
    } finally {
      if (mounted) setState(() => _busyMedia = false);
    }
  }

  Future<void> _removeBanner() async {
    if (_busyMedia) return;
    setState(() => _busyMedia = true);
    try {
      await ref.read(userProfileProvider.notifier).removeBanner();
      _showMessage(ref.read(appStringsProvider).profile.bannerRemoved);
    } finally {
      if (mounted) setState(() => _busyMedia = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final t = ref.watch(appStringsProvider);
    final pStrings = t.profile;
    final profileAsync = ref.watch(userProfileProvider);
    final profile = profileAsync.asData?.value ?? UserProfile.empty;

    if (!_syncedInitial && profileAsync.hasValue) {
      _syncedInitial = true;
      _nameController.text = profile.trimmedName;
    }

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
                                color: Colors.black.withAlpha(130),
                                shape: const CircleBorder(),
                                child: IconButton(
                                  tooltip: pStrings.bannerTooltip,
                                  onPressed: _busyMedia ? null : _pickBanner,
                                  icon: const Icon(
                                    Icons.photo_camera_rounded,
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
                                message: pStrings.avatarTooltip,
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
                            ValueListenableBuilder<TextEditingValue>(
                              valueListenable: _nameController,
                              builder: (context, value, _) {
                                final liveName = value.text.trim().isNotEmpty
                                    ? value.text.trim()
                                    : (profile.hasName
                                          ? profile.trimmedName
                                          : pStrings.defaultUser);
                                return Text(
                                  liveName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                );
                              },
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
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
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
                          pStrings.yourName,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _nameController,
                          maxLength: UserProfile.maxNameLength,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _saveName(),
                          decoration: InputDecoration(
                            labelText: pStrings.nameLabel,
                            hintText: pStrings.nameHint,
                            prefixIcon: const Icon(Icons.badge_outlined),
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: FilledButton.icon(
                            onPressed: _saveName,
                            icon: const Icon(Icons.check_rounded, size: 18),
                            label: Text(t.common.save),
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
                            Icons.account_circle_rounded,
                            color: cs.primary,
                          ),
                        ),
                        title: Text(
                          pStrings.avatarTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          pStrings.avatarSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (profile.hasAvatar)
                              IconButton(
                                tooltip: pStrings.removeAvatarTooltip,
                                onPressed: _busyMedia ? null : _removeAvatar,
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                            FilledButton.tonal(
                              onPressed: _busyMedia ? null : _pickAvatar,
                              child: Text(
                                profile.hasAvatar
                                    ? t.common.change
                                    : t.common.choose,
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
                            Icons.wallpaper_rounded,
                            color: cs.primary,
                          ),
                        ),
                        title: Text(
                          pStrings.bannerTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          pStrings.bannerSubtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (profile.hasBanner)
                              IconButton(
                                tooltip: pStrings.removeBannerTooltip,
                                onPressed: _busyMedia ? null : _removeBanner,
                                icon: const Icon(Icons.delete_outline_rounded),
                              ),
                            FilledButton.tonal(
                              onPressed: _busyMedia ? null : _pickBanner,
                              child: Text(
                                profile.hasBanner
                                    ? t.common.change
                                    : t.common.choose,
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
