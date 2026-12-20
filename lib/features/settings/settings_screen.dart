import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/localization/app_strings.dart';
import '../audio_advanced/audio_advanced_screen.dart';
import '../backup/widgets/backup_card.dart';
import '../home/home_customize_sheet.dart';
import '../personalization/models/personalization_models.dart';
import '../personalization/personalization_screen.dart';
import '../personalization/providers/personalization_provider.dart';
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
  AppLanguage? _draftLanguage;
  bool? _draftPerformanceMode;
  bool? _draftBatterySaverMode;
  bool _saving = false;

  bool _hasUnsavedChanges(AppPersonalization prefs) {
    return (_draftLanguage != null && _draftLanguage != prefs.language) ||
        (_draftPerformanceMode != null &&
            _draftPerformanceMode != prefs.performanceMode) ||
        (_draftBatterySaverMode != null &&
            _draftBatterySaverMode != prefs.batterySaverMode);
  }

  void _discardChanges(AppStrings strings) {
    setState(() {
      _draftLanguage = null;
      _draftPerformanceMode = null;
      _draftBatterySaverMode = null;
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
            ),
          );
      if (!mounted) return;
      final savedStrings = AppStrings(targetLanguage);
      setState(() {
        _draftLanguage = null;
        _draftPerformanceMode = null;
        _draftBatterySaverMode = null;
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

  Future<void> _showPlayerDesignAndGesturesSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final strings = ref.watch(appStringsProvider);
          final prefs = ref.watch(activePersonalizationProvider);
          return ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              Text(
                strings.tr('Diseño del reproductor', 'Player design'),
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final style in PlayerDesignStyle.curatedStyles)
                    ChoiceChip(
                      label: Text(strings.translate(style.label)),
                      selected: prefs.playerDesign == style,
                      onSelected: (_) {
                        ref
                            .read(personalizationProvider.notifier)
                            .modify((c) => c.copyWith(playerDesign: style));
                      },
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                strings.tr(
                  'Cambio de canción por gestos',
                  'Swipe gesture track change',
                ),
                style: Theme.of(context).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mode in PlayerScrollNavigationMode.values)
                    ChoiceChip(
                      label: Text(strings.translate(mode.label)),
                      selected: prefs.playerScrollMode == mode,
                      onSelected: (_) {
                        ref
                            .read(personalizationProvider.notifier)
                            .modify((c) => c.copyWith(playerScrollMode: mode));
                      },
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final prefs = ref.watch(activePersonalizationProvider);
    final profile = ref.watch(activeUserProfileProvider);
    final strings = ref.watch(appStringsProvider);

    final selectedLanguage = _draftLanguage ?? prefs.language;
    final performanceMode = _draftPerformanceMode ?? prefs.performanceMode;
    final batterySaverMode = _draftBatterySaverMode ?? prefs.batterySaverMode;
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
                title: strings.tr(
                  'Apariencia y reproducción',
                  'Appearance & playback',
                ),
                icon: LucideIcons.sparkles,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        LucideIcons.palette,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        strings.tr('Tema y colores', 'Theme & colors'),
                      ),
                      subtitle: Text(strings.translate(prefs.themePreset.label)),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const PersonalizationScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        LucideIcons.layoutDashboard,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        strings.tr(
                          'Inicio y navegación',
                          'Home & navigation',
                        ),
                      ),
                      subtitle: Text(
                        strings.tr(
                          'Secciones, pestañas y controles visibles',
                          'Visible sections, tabs, and controls',
                        ),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
                      onTap: () => showHomeCustomizeSheet(context),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        LucideIcons.disc3,
                        color: colorScheme.primary,
                      ),
                      title: Text(strings.tr('Reproductor', 'Player')),
                      subtitle: Text(
                        '${strings.translate(prefs.playerDesign.label)} · ${strings.translate(prefs.playerScrollMode.label)}',
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
                      onTap: () => _showPlayerDesignAndGesturesSheet(context),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        LucideIcons.slidersHorizontal,
                        color: colorScheme.primary,
                      ),
                      title: Text(
                        strings.tr(
                          'Audio y temporizador',
                          'Audio & sleep timer',
                        ),
                      ),
                      subtitle: Text(
                        strings.tr(
                          'Mezcla entre canciones y apagado automático',
                          'Song transitions and sleep timer',
                        ),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const AudioAdvancedScreen(),
                        ),
                      ),
                    ),
                    const Divider(height: 1, indent: 16, endIndent: 16),
                    ListTile(
                      leading: Icon(
                        LucideIcons.chartColumn,
                        color: colorScheme.primary,
                      ),
                      title: Text(strings.tr('Estadísticas', 'Statistics')),
                      subtitle: Text(
                        strings.tr(
                          'Tiempo escuchado, Top 10 y rachas',
                          'Listening time, Top 10, and streaks',
                        ),
                      ),
                      trailing: const Icon(LucideIcons.chevronRight, size: 18),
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
                title: strings.tr('Copia de seguridad', 'Backup'),
                icon: Icons.archive_outlined,
                color: colorScheme.primary,
              ),
              const SizedBox(height: 8),
              const BackupCard(),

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
                      leading: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.asset(
                          'ReddyMusic.png',
                          width: 36,
                          height: 36,
                          fit: BoxFit.cover,
                        ),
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
