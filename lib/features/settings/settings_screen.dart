import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_provider.dart';
import '../../core/localization/app_strings.dart';
import '../../core/platform/device_platform.dart';
import '../../core/scanner/scanner_provider.dart';
import '../audio_advanced/audio_advanced_screen.dart';
import '../backup/services/backup_service.dart';
import '../backup/widgets/backup_card.dart';
import '../home/home_customize_sheet.dart';
import '../library/screens/library_maintenance_screen.dart';
import '../onboarding/onboarding_screen.dart';
import '../personalization/models/personalization_models.dart';
import '../personalization/personalization_screen.dart';
import '../personalization/providers/personalization_provider.dart';
import '../premium/premium_screen.dart';
import '../profile/models/user_profile.dart';
import '../profile/profile_screen.dart';
import '../profile/providers/user_profile_provider.dart';
import '../profile/widgets/user_avatar.dart';
import '../wrapped/wrapped_screen.dart';
import 'widgets/music_folders_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  Future<void> _exportPreferences(
    BuildContext context,
    AppPersonalization prefs,
  ) async {
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Exportar copia de preferencias',
      fileName: 'reddy_music_preferences.json',
      bytes: Uint8List.fromList(utf8.encode(prefs.toJsonString())),
      mimeType: 'application/json',
    );
    if (savedUri == null) return;

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preferencias exportadas correctamente.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _importPreferences(BuildContext context, WidgetRef ref) async {
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Restaurar copia de preferencias (.json)',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    final file = picked.firstOrNull;
    if (file == null) return;

    try {
      final path = file.path;
      late final String raw;
      if (path != null && path.isNotEmpty) {
        final localFile = File(path);
        if (await localFile.length() >
            PersonalizationNotifier.maxThemeJsonBytes) {
          throw const FormatException(
            'El archivo de preferencias supera el límite permitido (256 KB).',
          );
        }
        raw = await localFile.readAsString();
      } else {
        final bytes = await file.readAsBytes();
        if (bytes.length > PersonalizationNotifier.maxThemeJsonBytes) {
          throw const FormatException(
            'El archivo de preferencias supera el límite permitido (256 KB).',
          );
        }
        raw = utf8.decode(bytes);
      }
      final parsed = AppPersonalization.fromJsonString(raw);
      await ref.read(personalizationProvider.notifier).replaceAll(parsed);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Preferencias restauradas correctamente.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('No se pudo restaurar el archivo: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(activePersonalizationProvider);
    final profile = ref.watch(activeUserProfileProvider);
    final notifier = ref.read(personalizationProvider.notifier);
    final strings = ref.watch(appStringsProvider);
    final deviceIdAsync = ref.watch(deviceIdProvider);
    final excludedAsync = ref.watch(excludedFoldersStreamProvider);

    return Scaffold(
      appBar: AppBar(title: Text(strings.settings)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
              _ProfileSummaryCard(
                profile: profile,
                titleFallback: strings.profile.title,
                subtitle: profile.hasName
                    ? strings.profile.settingsCardSubtitleSet
                    : strings.profile.settingsCardSubtitleEmpty,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ProfileScreen(),
                  ),
                ),
              ),
              const SizedBox(height: 22),
              _SectionHeader(
                title: strings.settingsSection.personalizationSection,
                icon: Icons.auto_awesome_outlined,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.palette_outlined,
                        color: colorScheme.primary,
                      ),
                      title: Text(strings.personalization),
                      subtitle: Text(
                        '${prefs.themePreset.label} · ${prefs.playerDesign.label} · ${prefs.miniPlayerStyle.label}',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PersonalizationScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        Icons.dashboard_customize_outlined,
                        color: colorScheme.primary,
                      ),
                      title: const Text('Personalizar pantalla de Inicio'),
                      subtitle: const Text(
                        'Ordenar secciones visibles y densidad de tarjetas',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => showHomeCustomizeSheet(context),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        Icons.workspace_premium_outlined,
                        color: colorScheme.primary,
                      ),
                      title: Text(strings.premium),
                      subtitle: Text(strings.premiumFreeBadge),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PremiumScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        Icons.equalizer_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(strings.settingsSection.audioAdvancedTitle),
                      subtitle: Text(
                        strings.settingsSection.audioAdvancedSubtitle,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AudioAdvancedScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        Icons.insights_rounded,
                        color: colorScheme.primary,
                      ),
                      title: Text(strings.stats),
                      subtitle: Text(strings.settingsSection.pulseSubtitle),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const WrappedScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              _SectionHeader(
                title: strings.settingsSection.librarySection,
                icon: Icons.folder_copy_outlined,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              const MusicFoldersCard(),
              const SizedBox(height: 12),
              Card(
                margin: EdgeInsets.zero,
                child: ListTile(
                  leading: Icon(
                    Icons.cleaning_services_rounded,
                    color: colorScheme.primary,
                  ),
                  title: Text(strings.maintenance.title),
                  subtitle: Text(strings.maintenance.settingsSubtitle),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const LibraryMaintenanceScreen(),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Filtros de escaneo local',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Duración mínima: ${prefs.scanFilters.minDurationSeconds} s',
                      ),
                      Slider(
                        value: prefs.scanFilters.minDurationSeconds.toDouble(),
                        min: 0,
                        max: 120,
                        divisions: 24,
                        onChanged: (v) => notifier.modify(
                          (c) => c.copyWith(
                            scanFilters: c.scanFilters.copyWith(
                              minDurationSeconds: v.round(),
                            ),
                          ),
                        ),
                      ),
                      Text(
                        'Tamaño mínimo: ${prefs.scanFilters.minFileSizeKb} KB',
                      ),
                      Slider(
                        value: prefs.scanFilters.minFileSizeKb.toDouble(),
                        min: 0,
                        max: 2000,
                        divisions: 20,
                        onChanged: (v) => notifier.modify(
                          (c) => c.copyWith(
                            scanFilters: c.scanFilters.copyWith(
                              minFileSizeKb: v.round(),
                            ),
                          ),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Ocultar grabaciones, notas de voz y tonos',
                        ),
                        subtitle: const Text(
                          'Filtra carpetas típicas como Call Recordings, WhatsApp Audio y Ringtones',
                        ),
                        value: prefs.scanFilters.hideVoiceNotesAndRingtones,
                        onChanged: (v) => notifier.modify(
                          (c) => c.copyWith(
                            scanFilters: c.scanFilters.copyWith(
                              hideVoiceNotesAndRingtones: v,
                            ),
                          ),
                        ),
                      ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Carpetas excluidas',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => ref
                                .read(scannerControllerProvider.notifier)
                                .pickAndExcludeFolder(),
                            icon: const Icon(Icons.block_rounded, size: 17),
                            label: const Text('Excluir carpeta'),
                          ),
                        ],
                      ),
                      excludedAsync.when(
                        loading: () => const SizedBox.shrink(),
                        error: (_, _) => const SizedBox.shrink(),
                        data: (excluded) {
                          if (excluded.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text(
                                'No hay carpetas excluidas.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.onSurfaceVariant,
                                ),
                              ),
                            );
                          }
                          return Column(
                            children: [
                              for (final folder in excluded)
                                ListTile(
                                  dense: true,
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.folder_off_outlined,
                                    size: 19,
                                  ),
                                  title: Text(
                                    folder.path,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  trailing: IconButton(
                                    tooltip: 'Quitar exclusión',
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () => ref
                                        .read(
                                          scannerControllerProvider.notifier,
                                        )
                                        .removeExcludedFolder(folder.id),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),

              _SectionHeader(
                title: 'Idioma y rendimiento',
                icon: Icons.tune_rounded,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Idioma de la aplicación',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<AppLanguage>(
                        segments: const [
                          ButtonSegment(
                            value: AppLanguage.es,
                            label: Text('Español'),
                          ),
                          ButtonSegment(
                            value: AppLanguage.en,
                            label: Text('English'),
                          ),
                        ],
                        selected: {prefs.language},
                        onSelectionChanged: (sel) => notifier.modify(
                          (c) => c.copyWith(language: sel.first),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          strings.settingsSection.performanceModeTitle,
                        ),
                        subtitle: Text(
                          strings.settingsSection.performanceModeSubtitle,
                        ),
                        value: prefs.performanceMode,
                        onChanged: (v) => notifier.modify(
                          (c) => c.copyWith(performanceMode: v),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.settingsSection.batterySaverTitle),
                        subtitle: Text(
                          strings.settingsSection.batterySaverSubtitle,
                        ),
                        value: prefs.batterySaverMode,
                        onChanged: (v) => notifier.modify(
                          (c) => c.copyWith(batterySaverMode: v),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),

              _SectionHeader(
                title: strings.settingsSection.backupSection,
                icon: Icons.archive_outlined,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              const BackupCard(),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Copia de seguridad de preferencias visuales',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _exportPreferences(context, prefs),
                            icon: const Icon(
                              Icons.upload_file_outlined,
                              size: 18,
                            ),
                            label: const Text('Exportar preferencias'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _importPreferences(context, ref),
                            icon: const Icon(
                              Icons.restore_page_outlined,
                              size: 18,
                            ),
                            label: const Text('Restaurar preferencias'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),

              _SectionHeader(
                title: 'Acerca de Reddy Music',
                icon: Icons.info_outline_rounded,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.devices_outlined),
                      title: const Text('Plataforma detectada'),
                      subtitle: Text(
                        '${DevicePlatform.displayName} (${DevicePlatform.deviceTypeKey})',
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.fingerprint_outlined),
                      title: const Text('ID local del dispositivo (SQLite)'),
                      subtitle: deviceIdAsync.when(
                        data: (id) => SelectableText(
                          id,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontFamily: 'monospace',
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                        loading: () => const Text('Inicializando SQLite...'),
                        error: (error, _) => Text(
                          'Error al leer SQLite: $error',
                          style: TextStyle(color: colorScheme.error),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.waving_hand_outlined),
                      title: const Text('Ver guía de bienvenida'),
                      subtitle: const Text(
                        'Repite la configuración guiada de permisos, tema y gestos',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const OnboardingScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.gavel_rounded),
                      title: const Text('Licencias de código abierto'),
                      subtitle: const Text(
                        'Versión ${BackupService.appVersion} · Incluye aviso LGPL v3 (libmpv).',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        showLicensePage(
                          context: context,
                          applicationName: 'Reddy Music',
                          applicationVersion: BackupService.appVersion,
                          applicationLegalese:
                              'Reproductor local offline. En Windows/Linux utiliza '
                              'libmpv enlazada dinámicamente bajo licencia LGPL v3.',
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.icon,
    required this.color,
  });

  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.3,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileSummaryCard extends StatelessWidget {
  const _ProfileSummaryCard({
    required this.profile,
    required this.titleFallback,
    required this.subtitle,
    required this.onTap,
  });

  final UserProfile profile;
  final String titleFallback;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final bannerPath = profile.bannerPath;

    Widget bannerFallback() {
      return DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              cs.primary.withAlpha(140),
              cs.primaryContainer.withAlpha(160),
              cs.surfaceContainerHighest,
            ],
          ),
        ),
      );
    }

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 64,
              child: (bannerPath != null && bannerPath.isNotEmpty)
                  ? Image.file(
                      File(bannerPath),
                      fit: BoxFit.cover,
                      cacheWidth: 760,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => bannerFallback(),
                    )
                  : bannerFallback(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 14),
              child: Row(
                children: [
                  UserAvatar(profile: profile, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.hasName ? profile.trimmedName : titleFallback,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
