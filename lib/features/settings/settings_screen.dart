import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/localization/app_strings.dart';
import '../../core/scanner/scanner_provider.dart';
import '../audio_advanced/audio_advanced_screen.dart';
import '../backup/widgets/backup_card.dart';
import '../home/home_customize_sheet.dart';
import '../library/screens/library_maintenance_screen.dart';
import '../personalization/models/personalization_models.dart';
import '../personalization/personalization_screen.dart';
import '../personalization/providers/personalization_provider.dart';
import '../premium/premium_screen.dart';
import '../profile/models/user_profile.dart';
import '../profile/profile_screen.dart';
import '../profile/providers/user_profile_provider.dart';
import '../profile/widgets/user_avatar.dart';
import '../wrapped/wrapped_screen.dart';
import 'legal_document_screen.dart';
import 'widgets/music_folders_card.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  int? _draftMinDurationSeconds;
  int? _draftMinFileSizeKb;
  bool? _draftHideVoiceNotes;
  AppLanguage? _draftLanguage;
  bool? _draftPerformanceMode;
  bool? _draftBatterySaverMode;
  bool? _draftShowSongsTab;
  bool? _draftShowArtistsTab;
  bool? _draftShowAlbumsTab;
  bool? _draftShowPlaylistsTab;
  bool _saving = false;

  bool _hasUnsavedChanges(AppPersonalization prefs) {
    return (_draftMinDurationSeconds != null &&
            _draftMinDurationSeconds != prefs.scanFilters.minDurationSeconds) ||
        (_draftMinFileSizeKb != null &&
            _draftMinFileSizeKb != prefs.scanFilters.minFileSizeKb) ||
        (_draftHideVoiceNotes != null &&
            _draftHideVoiceNotes !=
                prefs.scanFilters.hideVoiceNotesAndRingtones) ||
        (_draftLanguage != null && _draftLanguage != prefs.language) ||
        (_draftPerformanceMode != null &&
            _draftPerformanceMode != prefs.performanceMode) ||
        (_draftBatterySaverMode != null &&
            _draftBatterySaverMode != prefs.batterySaverMode) ||
        (_draftShowSongsTab != null &&
            _draftShowSongsTab != prefs.showSongsTab) ||
        (_draftShowArtistsTab != null &&
            _draftShowArtistsTab != prefs.showArtistsTab) ||
        (_draftShowAlbumsTab != null &&
            _draftShowAlbumsTab != prefs.showAlbumsTab) ||
        (_draftShowPlaylistsTab != null &&
            _draftShowPlaylistsTab != prefs.showPlaylistsTab);
  }

  void _discardChanges(AppStrings strings) {
    setState(() {
      _draftMinDurationSeconds = null;
      _draftMinFileSizeKb = null;
      _draftHideVoiceNotes = null;
      _draftLanguage = null;
      _draftPerformanceMode = null;
      _draftBatterySaverMode = null;
      _draftShowSongsTab = null;
      _draftShowArtistsTab = null;
      _draftShowAlbumsTab = null;
      _draftShowPlaylistsTab = null;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            strings.tr('Cambios descartados.', 'Changes discarded.'),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _saveChanges(AppPersonalization prefs) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final targetLanguage = _draftLanguage ?? prefs.language;
      await ref
          .read(personalizationProvider.notifier)
          .modify(
            (c) => c.copyWith(
              language: targetLanguage,
              performanceMode: _draftPerformanceMode ?? c.performanceMode,
              batterySaverMode: _draftBatterySaverMode ?? c.batterySaverMode,
              showSongsTab: _draftShowSongsTab ?? c.showSongsTab,
              showArtistsTab: _draftShowArtistsTab ?? c.showArtistsTab,
              showAlbumsTab: _draftShowAlbumsTab ?? c.showAlbumsTab,
              showPlaylistsTab: _draftShowPlaylistsTab ?? c.showPlaylistsTab,
              scanFilters: c.scanFilters.copyWith(
                minDurationSeconds:
                    _draftMinDurationSeconds ??
                    c.scanFilters.minDurationSeconds,
                minFileSizeKb:
                    _draftMinFileSizeKb ?? c.scanFilters.minFileSizeKb,
                hideVoiceNotesAndRingtones:
                    _draftHideVoiceNotes ??
                    c.scanFilters.hideVoiceNotesAndRingtones,
              ),
            ),
          );
      if (!mounted) return;
      final savedStrings = AppStrings(targetLanguage);
      setState(() {
        _draftMinDurationSeconds = null;
        _draftMinFileSizeKb = null;
        _draftHideVoiceNotes = null;
        _draftLanguage = null;
        _draftPerformanceMode = null;
        _draftBatterySaverMode = null;
        _draftShowSongsTab = null;
        _draftShowArtistsTab = null;
        _draftShowAlbumsTab = null;
        _draftShowPlaylistsTab = null;
        _saving = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              savedStrings.tr(
                'Configuración guardada correctamente.',
                'Settings saved successfully.',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (e) {
      if (!mounted) return;
      final s = ref.read(appStringsProvider);
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              s.tr(
                'No se pudo guardar la configuración: $e',
                'Could not save settings: $e',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _exportPreferences(
    BuildContext context,
    WidgetRef ref,
    AppPersonalization prefs,
  ) async {
    final s = ref.read(appStringsProvider);
    final savedUri = await FilePicker.saveFile(
      dialogTitle: s.translate('Exportar copia de preferencias'),
      fileName: 'reddy_music_preferences.json',
      bytes: Uint8List.fromList(utf8.encode(prefs.toJsonString())),
      mimeType: 'application/json',
    );
    if (savedUri == null) return;

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.translate('Preferencias exportadas correctamente.')),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _importPreferences(BuildContext context, WidgetRef ref) async {
    final s = ref.read(appStringsProvider);
    final picked = await FilePicker.pickFiles(
      dialogTitle: s.translate('Restaurar copia de preferencias (.json)'),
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
          throw FormatException(
            s.tr(
              'El archivo de preferencias supera el límite permitido (256 KB).',
              'The preferences file exceeds the allowed limit (256 KB).',
            ),
          );
        }
        raw = await localFile.readAsString();
      } else {
        final bytes = await file.readAsBytes();
        if (bytes.length > PersonalizationNotifier.maxThemeJsonBytes) {
          throw FormatException(
            s.tr(
              'El archivo de preferencias supera el límite permitido (256 KB).',
              'The preferences file exceeds the allowed limit (256 KB).',
            ),
          );
        }
        raw = utf8.decode(bytes);
      }
      final parsed = AppPersonalization.fromJsonString(raw);
      await ref.read(personalizationProvider.notifier).replaceAll(parsed);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.translate('Preferencias restauradas correctamente.'),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              s.tr(
                'No se pudo restaurar el archivo: $e',
                'Could not restore file: $e',
              ),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(activePersonalizationProvider);
    final profile = ref.watch(activeUserProfileProvider);
    final strings = ref.watch(appStringsProvider);
    final excludedAsync = ref.watch(excludedFoldersStreamProvider);

    final minDurationSeconds =
        _draftMinDurationSeconds ?? prefs.scanFilters.minDurationSeconds;
    final minFileSizeKb =
        _draftMinFileSizeKb ?? prefs.scanFilters.minFileSizeKb;
    final hideVoiceNotes =
        _draftHideVoiceNotes ?? prefs.scanFilters.hideVoiceNotesAndRingtones;
    final selectedLanguage = _draftLanguage ?? prefs.language;
    final performanceMode = _draftPerformanceMode ?? prefs.performanceMode;
    final batterySaverMode = _draftBatterySaverMode ?? prefs.batterySaverMode;
    final showSongsTab = _draftShowSongsTab ?? prefs.showSongsTab;
    final showArtistsTab = _draftShowArtistsTab ?? prefs.showArtistsTab;
    final showAlbumsTab = _draftShowAlbumsTab ?? prefs.showAlbumsTab;
    final showPlaylistsTab = _draftShowPlaylistsTab ?? prefs.showPlaylistsTab;
    final hasChanges = _hasUnsavedChanges(prefs);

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
                        '${strings.translate(prefs.themePreset.label)} · ${strings.translate(prefs.playerDesign.label)} · ${strings.translate(prefs.miniPlayerStyle.label)}',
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
                      title: Text(
                        strings.translate('Personalizar pantalla de Inicio'),
                      ),
                      subtitle: Text(
                        strings.translate(
                          'Ordenar secciones visibles y densidad de tarjetas',
                        ),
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
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.tr(
                          'Pestañas de la barra inferior',
                          'Bottom navigation tabs',
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.tr(
                          'Elige qué apartados mostrar en la barra inferior',
                          'Choose which sections to show in the bottom bar',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.tr('Canciones', 'Songs')),
                        value: showSongsTab,
                        onChanged: (v) =>
                            setState(() => _draftShowSongsTab = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.tr('Artistas', 'Artists')),
                        value: showArtistsTab,
                        onChanged: (v) =>
                            setState(() => _draftShowArtistsTab = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.tr('Álbumes', 'Albums')),
                        value: showAlbumsTab,
                        onChanged: (v) =>
                            setState(() => _draftShowAlbumsTab = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.navPlaylists),
                        value: showPlaylistsTab,
                        onChanged: (v) =>
                            setState(() => _draftShowPlaylistsTab = v),
                      ),
                    ],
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
                        strings.tr(
                          'Opciones del reproductor',
                          'Player quick actions',
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.tr(
                          'Activa o quita los accesos rápidos en el reproductor',
                          'Show or hide quick action buttons in the player',
                        ),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.tr('Cola', 'Queue')),
                        value: prefs.showPlayerQueue,
                        onChanged: (v) => ref
                            .read(personalizationProvider.notifier)
                            .modify((c) => c.copyWith(showPlayerQueue: v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.tr('Letras', 'Lyrics')),
                        value: prefs.showPlayerLyrics,
                        onChanged: (v) => ref
                            .read(personalizationProvider.notifier)
                            .modify((c) => c.copyWith(showPlayerLyrics: v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          strings.tr(
                            'Audio / Ecualizador',
                            'Audio / Equalizer',
                          ),
                        ),
                        value: prefs.showPlayerEqualizer,
                        onChanged: (v) => ref
                            .read(personalizationProvider.notifier)
                            .modify((c) => c.copyWith(showPlayerEqualizer: v)),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.tr('Temporizador', 'Sleep timer')),
                        value: prefs.showPlayerSleepTimer,
                        onChanged: (v) => ref
                            .read(personalizationProvider.notifier)
                            .modify((c) => c.copyWith(showPlayerSleepTimer: v)),
                      ),
                    ],
                  ),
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
                        strings.translate('Filtros de escaneo local'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        strings.tr(
                          'Duración mínima: $minDurationSeconds s',
                          'Minimum duration: $minDurationSeconds s',
                        ),
                      ),
                      Slider(
                        value: minDurationSeconds.toDouble(),
                        min: 0,
                        max: 120,
                        divisions: 24,
                        onChanged: (v) => setState(
                          () => _draftMinDurationSeconds = v.round(),
                        ),
                      ),
                      Text(
                        strings.tr(
                          'Tamaño mínimo: $minFileSizeKb KB',
                          'Minimum size: $minFileSizeKb KB',
                        ),
                      ),
                      Slider(
                        value: minFileSizeKb.toDouble(),
                        min: 0,
                        max: 2000,
                        divisions: 20,
                        onChanged: (v) =>
                            setState(() => _draftMinFileSizeKb = v.round()),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          strings.translate(
                            'Ocultar grabaciones, notas de voz y tonos',
                          ),
                        ),
                        subtitle: Text(
                          strings.translate(
                            'Filtra carpetas típicas como Call Recordings, WhatsApp Audio y Ringtones',
                          ),
                        ),
                        value: hideVoiceNotes,
                        onChanged: (v) =>
                            setState(() => _draftHideVoiceNotes = v),
                      ),
                      const Divider(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              strings.translate('Carpetas excluidas'),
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
                            label: Text(strings.translate('Excluir carpeta')),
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
                                strings.translate('No hay carpetas excluidas.'),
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
                                    tooltip: strings.translate(
                                      'Quitar exclusión',
                                    ),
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
                title: strings.translate('Idioma y rendimiento'),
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
                        strings.translate('Idioma de la aplicación'),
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
                        selected: {selectedLanguage},
                        onSelectionChanged: (sel) =>
                            setState(() => _draftLanguage = sel.first),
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
                        value: performanceMode,
                        onChanged: (v) =>
                            setState(() => _draftPerformanceMode = v),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(strings.settingsSection.batterySaverTitle),
                        subtitle: Text(
                          strings.settingsSection.batterySaverSubtitle,
                        ),
                        value: batterySaverMode,
                        onChanged: (v) =>
                            setState(() => _draftBatterySaverMode = v),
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
                        strings.translate(
                          'Copia de seguridad de preferencias visuales',
                        ),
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
                            onPressed: () =>
                                _exportPreferences(context, ref, prefs),
                            icon: const Icon(
                              Icons.upload_file_outlined,
                              size: 18,
                            ),
                            label: Text(
                              strings.translate('Exportar preferencias'),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _importPreferences(context, ref),
                            icon: const Icon(
                              Icons.restore_page_outlined,
                              size: 18,
                            ),
                            label: Text(
                              strings.translate('Restaurar preferencias'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 22),

              _SectionHeader(
                title: strings.translate('Acerca de Reddy Music'),
                icon: Icons.info_outline_rounded,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.music_note_rounded,
                        color: colorScheme.primary,
                      ),
                      title: const Text('Reddy Music'),
                      subtitle: Text(
                        strings.isEnglish
                            ? 'Version 1.0.0 · Local offline music player'
                            : 'Versión 1.0.0 · Reproductor de música local sin conexión',
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.privacy_tip_outlined),
                      title: Text(
                        strings.tr('Política de privacidad', 'Privacy Policy'),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const LegalDocumentScreen(
                            type: LegalDocumentType.privacyPolicy,
                          ),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: Text(
                        strings.tr(
                          'Términos y condiciones',
                          'Terms & Conditions',
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const LegalDocumentScreen(
                            type: LegalDocumentType.termsAndConditions,
                          ),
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
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: theme.scaffoldBackgroundColor,
            border: Border(
              top: BorderSide(color: colorScheme.outlineVariant.withAlpha(90)),
            ),
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: (!hasChanges || _saving)
                          ? null
                          : () => _discardChanges(strings),
                      child: Text(strings.cancel),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: (!hasChanges || _saving)
                          ? null
                          : () => _saveChanges(prefs),
                      icon: _saving
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: colorScheme.onPrimary,
                              ),
                            )
                          : const Icon(Icons.check_rounded, size: 18),
                      label: Text(
                        _saving
                            ? strings.tr('Guardando...', 'Saving...')
                            : strings.translate('Guardar cambios'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
