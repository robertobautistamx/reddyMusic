import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/database_provider.dart';
import '../../core/theme/app_theme.dart';
import '../home/home_customize_sheet.dart';
import 'models/personalization_models.dart';
import 'providers/personalization_provider.dart';
import 'widgets/advanced_color_picker_dialog.dart';
import 'widgets/motion_gallery_sheet.dart';
import 'widgets/visualizer_studio_sheet.dart';

class PersonalizationScreen extends ConsumerStatefulWidget {
  const PersonalizationScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<PersonalizationScreen> createState() =>
      _PersonalizationScreenState();
}

class _PersonalizationScreenState extends ConsumerState<PersonalizationScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late AppPersonalization _draft;
  bool _dirty = false;
  LibrarySectionKey _selectedLibrarySection = LibrarySectionKey.songs;

  @override
  void initState() {
    super.initState();
    _draft = ref.read(activePersonalizationProvider);
    _tabController = TabController(
      length: 11,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 10),
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _editDraft(AppPersonalization Function(AppPersonalization c) fn) {
    setState(() {
      _draft = fn(_draft);
      _dirty = true;
    });
  }

  Future<void> _saveChanges() async {
    final strings = ref.read(appStringsProvider);
    await ref.read(personalizationProvider.notifier).replaceAll(_draft);
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          strings.tr('Personalización guardada.', 'Personalization saved.'),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _cancelChanges() {
    setState(() {
      _draft = ref.read(activePersonalizationProvider);
      _dirty = false;
    });
  }

  Future<void> _restoreDefaults() async {
    const defaults = AppPersonalization(onboardingCompleted: true);
    setState(() {
      _draft = defaults;
      _dirty = true;
    });
  }

  Future<void> _saveNamedTheme() async {
    final strings = ref.read(appStringsProvider);
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          strings.tr('Guardar tema personalizado', 'Save custom theme'),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: strings.tr('Nombre del tema', 'Theme name'),
            hintText: strings.tr('Ej. Noche Esmeralda', 'e.g. Emerald Night'),
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(strings.tr('Cancelar', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(strings.tr('Guardar', 'Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.isEmpty) return;

    await ref
        .read(customThemesDaoProvider)
        .saveTheme(name: name, configJson: _draft.exportThemeJson(name));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.tr(
              'Tema “$name” guardado en tu colección.',
              'Theme “$name” saved to your collection.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _exportThemeJson() async {
    final strings = ref.read(appStringsProvider);
    final jsonContent = _draft.exportThemeJson(_draft.themePreset.label);
    final savedUri = await FilePicker.saveFile(
      dialogTitle: strings.tr(
        'Exportar tema de Reddy Music',
        'Export Reddy Music theme',
      ),
      fileName: 'reddy_theme_${_draft.themePreset.name}.json',
      bytes: Uint8List.fromList(utf8.encode(jsonContent)),
      mimeType: 'application/json',
    );
    if (savedUri == null) return;

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.tr(
              'Tema exportado correctamente.',
              'Theme exported successfully.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _importThemeJson() async {
    final strings = ref.read(appStringsProvider);
    final picked = await FilePicker.pickFiles(
      dialogTitle: strings.tr(
        'Importar archivo de tema (.json)',
        'Import theme file (.json)',
      ),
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
            strings.tr(
              'El archivo de tema supera el límite permitido (256 KB).',
              'The theme file exceeds the allowed limit (256 KB).',
            ),
          );
        }
        raw = await localFile.readAsString();
      } else {
        final bytes = await file.readAsBytes();
        if (bytes.length > PersonalizationNotifier.maxThemeJsonBytes) {
          throw FormatException(
            strings.tr(
              'El archivo de tema supera el límite permitido (256 KB).',
              'The theme file exceeds the allowed limit (256 KB).',
            ),
          );
        }
        raw = utf8.decode(bytes);
      }
      final name = await ref
          .read(personalizationProvider.notifier)
          .importThemeJson(raw);
      if (!mounted) return;
      setState(() {
        _draft = ref.read(activePersonalizationProvider);
        _dirty = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            strings.tr(
              'Tema “$name” importado y aplicado.',
              'Theme “$name” imported and applied.',
            ),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              strings.tr(
                'Error al importar tema: $e',
                'Error importing theme: $e',
              ),
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewTheme = AppTheme.buildTheme(personalization: _draft);
    final savedThemesAsync = ref.watch(savedCustomThemesProvider);
    final strings = ref.watch(appStringsProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.tr('Personalización', 'Personalization')),
        actions: [
          if (_dirty)
            IconButton(
              tooltip: strings.tr('Cancelar cambios', 'Cancel changes'),
              onPressed: _cancelChanges,
              icon: const Icon(Icons.close_rounded),
            ),
          IconButton(
            tooltip: strings.tr(
              'Restaurar predeterminados',
              'Restore defaults',
            ),
            onPressed: _restoreDefaults,
            icon: const Icon(Icons.restore_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              onPressed: _dirty ? _saveChanges : null,
              child: Text(strings.tr('Guardar', 'Save')),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Theme(
              data: previewTheme,
              child: _LiveThemePreviewCard(draft: _draft, dirty: _dirty),
            ),
          ),

          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: strings.tr('Temas', 'Themes')),
              Tab(text: strings.tr('Colores', 'Colors')),
              Tab(text: strings.tr('Fondos', 'Backgrounds')),
              Tab(text: strings.tr('Reproductor', 'Player')),
              Tab(text: strings.tr('Biblioteca', 'Library')),
              Tab(text: strings.tr('Animaciones', 'Animations')),
              Tab(text: strings.tr('Tipografía', 'Typography')),
              Tab(text: strings.tr('Batería', 'Battery')),
              Tab(text: strings.tr('Mini reproductor', 'Mini player')),
              Tab(text: strings.tr('Navegación', 'Navigation')),
              Tab(text: strings.tr('Inicio', 'Home')),
            ],
          ),

          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildThemesTab(savedThemesAsync),
                _buildColorsTab(),
                _buildBackgroundsTab(),
                _buildPlayerTab(),
                _buildLibraryTab(),
                _buildAnimationsTab(),
                _buildTypographyTab(),
                _buildBatteryTab(),
                _buildMiniPlayerTab(),
                _buildNavigationTab(),
                _buildHomeTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildThemesTab(AsyncValue<List<dynamic>> savedThemesAsync) {
    final strings = ref.watch(appStringsProvider);
    final savedThemes = savedThemesAsync.asData?.value ?? const [];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: _saveNamedTheme,
              icon: const Icon(Icons.bookmark_add_outlined, size: 18),
              label: Text(
                strings.tr('Guardar tema con nombre', 'Save named theme'),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _exportThemeJson,
              icon: const Icon(Icons.upload_file_outlined, size: 18),
              label: Text(strings.tr('Exportar .JSON', 'Export .JSON')),
            ),
            OutlinedButton.icon(
              onPressed: _importThemeJson,
              icon: const Icon(Icons.file_open_outlined, size: 18),
              label: Text(strings.tr('Importar .JSON', 'Import .JSON')),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          strings.tr('15 temas predeterminados', '15 preset themes'),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: ThemePresetId.values.length,
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 190,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 2.05,
          ),
          itemBuilder: (context, index) {
            final preset = ThemePresetId.values[index];
            final selected = _draft.themePreset == preset;
            return InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _editDraft(
                (c) => c.copyWith(
                  themePreset: preset,
                  colorRoles: const CustomColorRoles(),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: preset.surfaceBackground,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: selected
                        ? preset.seedColor
                        : Colors.grey.withAlpha(90),
                    width: selected ? 2.4 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: preset.seedColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        strings.translate(preset.label),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: preset.brightness == Brightness.dark
                              ? Colors.white
                              : Colors.black87,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        if (savedThemes.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text(
            strings.tr('Tus temas guardados', 'Your saved themes'),
            style: Theme.of(context).textTheme.titleSmall
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final t in savedThemes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.palette_rounded),
              title: Text(t.name as String),
              trailing: IconButton(
                tooltip: strings.tr('Eliminar tema', 'Delete theme'),
                icon: const Icon(Icons.delete_outline_rounded),
                onPressed: () => ref
                    .read(customThemesDaoProvider)
                    .deleteTheme(t.id as String),
              ),
              onTap: () async {
                await ref
                    .read(personalizationProvider.notifier)
                    .importThemeJson(t.configJson as String);
                if (mounted) {
                  setState(() {
                    _draft = ref.read(activePersonalizationProvider);
                    _dirty = false;
                  });
                }
              },
            ),
        ],
      ],
    );
  }

  Widget _buildColorsTab() {
    final strings = ref.watch(appStringsProvider);
    final previewTheme = AppTheme.buildTheme(personalization: _draft);
    final tokens = ReddyColorTokens.of(context);
    final roles = _draft.colorRoles;
    final cs = previewTheme.colorScheme;

    final roleItems =
        <
          ({
            String label,
            int? value,
            Color fallback,
            bool allowAlpha,
            CustomColorRoles Function(CustomColorRoles r, int? v) apply,
          })
        >[
          (
            label: strings.tr('Color principal', 'Primary color'),
            value: roles.primary,
            fallback: cs.primary,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearPrimary: true)
                : r.copyWith(primary: v),
          ),
          (
            label: strings.tr('Color secundario', 'Secondary color'),
            value: roles.secondary,
            fallback: cs.secondary,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearSecondary: true)
                : r.copyWith(secondary: v),
          ),
          (
            label: strings.tr('Color de fondo', 'Background color'),
            value: roles.background,
            fallback: cs.surface,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearBackground: true)
                : r.copyWith(background: v),
          ),
          (
            label: strings.tr('Color de botones', 'Button color'),
            value: roles.button,
            fallback: tokens.buttonColor,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearButton: true)
                : r.copyWith(button: v),
          ),
          (
            label: strings.tr('Color de iconos', 'Icon color'),
            value: roles.icon,
            fallback: tokens.iconColor,
            allowAlpha: false,
            apply: (r, v) =>
                v == null ? r.copyWith(clearIcon: true) : r.copyWith(icon: v),
          ),
          (
            label: strings.tr('Color de textos', 'Text color'),
            value: roles.text,
            fallback: cs.onSurface,
            allowAlpha: false,
            apply: (r, v) =>
                v == null ? r.copyWith(clearText: true) : r.copyWith(text: v),
          ),
          (
            label: strings.tr('Barra de progreso', 'Progress bar'),
            value: roles.progressBar,
            fallback: tokens.progressBar,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearProgressBar: true)
                : r.copyWith(progressBar: v),
          ),
          (
            label: strings.tr(
              'Fondo del mini reproductor',
              'Mini player background',
            ),
            value: roles.miniPlayer,
            fallback: tokens.miniPlayerSurface,
            allowAlpha: true,
            apply: (r, v) => v == null
                ? r.copyWith(clearMiniPlayer: true)
                : r.copyWith(miniPlayer: v),
          ),
          (
            label: strings.tr('Barra de navegación', 'Navigation bar'),
            value: roles.navigation,
            fallback: tokens.navigationSurface,
            allowAlpha: true,
            apply: (r, v) => v == null
                ? r.copyWith(clearNavigation: true)
                : r.copyWith(navigation: v),
          ),
          (
            label: strings.tr('Color de favoritos', 'Favorites color'),
            value: roles.favorite,
            fallback: tokens.favoriteColor,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearFavorite: true)
                : r.copyWith(favorite: v),
          ),
          (
            label: strings.tr('Elementos seleccionados', 'Selected items'),
            value: roles.selected,
            fallback: tokens.selectedColor,
            allowAlpha: true,
            apply: (r, v) => v == null
                ? r.copyWith(clearSelected: true)
                : r.copyWith(selected: v),
          ),
        ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      children: [
        if (roles.hasAnyOverride)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => _editDraft(
                (c) => c.copyWith(colorRoles: const CustomColorRoles()),
              ),
              icon: const Icon(Icons.cleaning_services_outlined, size: 18),
              label: Text(
                strings.tr(
                  'Limpiar personalizaciones de color',
                  'Clear color overrides',
                ),
              ),
            ),
          ),
        for (final item in roleItems)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.label),
            subtitle: Text(
              item.value != null
                  ? '#${(item.value! & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}'
                  : strings.tr('Automático del tema', 'Theme automatic'),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.value != null)
                  IconButton(
                    tooltip: strings.tr('Restablecer rol', 'Reset role'),
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () => _editDraft(
                      (c) => c.copyWith(
                        colorRoles: item.apply(c.colorRoles, null),
                      ),
                    ),
                  ),
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: item.value != null
                        ? Color(item.value!)
                        : item.fallback,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                ),
              ],
            ),
            onTap: () async {
              final picked = await showAdvancedColorPickerDialog(
                context,
                initialColor: item.value != null
                    ? Color(item.value!)
                    : item.fallback,
                title: item.label,
                allowAlpha: item.allowAlpha,
                recentColors: _draft.recentColors,
                favoriteColors: _draft.favoriteColors,
                onToggleFavorite: (argb) {
                  final favs = List<int>.of(_draft.favoriteColors);
                  if (favs.contains(argb)) {
                    favs.remove(argb);
                  } else {
                    favs.insert(0, argb);
                  }
                  _editDraft((c) => c.copyWith(favoriteColors: favs));
                },
              );
              if (picked != null) {
                final argb = picked.toARGB32();
                final recents = [
                  argb,
                  for (final v in _draft.recentColors)
                    if (v != argb) v,
                ].take(12).toList();
                _editDraft(
                  (c) => c.copyWith(
                    recentColors: recents,
                    colorRoles: item.apply(c.colorRoles, argb),
                  ),
                );
              }
            },
          ),
      ],
    );
  }

  Widget _buildBackgroundsTab() {
    final strings = ref.watch(appStringsProvider);
    final blurSigma = _draft.playerBlurSigma.clamp(4.0, 18.0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            strings.tr(
              'Colores dinámicos de la portada',
              'Dynamic cover colors',
            ),
          ),
          subtitle: Text(
            strings.tr(
              'Extrae tonos armónicos y alto contraste de la canción actual',
              'Extracts harmonious tones and high contrast from the current song',
            ),
          ),
          value: _draft.useDynamicCoverColors,
          onChanged: (v) =>
              _editDraft((c) => c.copyWith(useDynamicCoverColors: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            strings.tr(
              'Fondo desenfocado en el reproductor',
              'Blurred player background',
            ),
          ),
          subtitle: Text(
            strings.tr(
              'Opcional: añade portada difuminada (desactívalo para ahorrar batería)',
              'Optional: adds a blurred cover (disable to save battery)',
            ),
          ),
          value: _draft.playerBlurBackground,
          onChanged: (v) =>
              _editDraft((c) => c.copyWith(playerBlurBackground: v)),
        ),
        if (_draft.playerBlurBackground) ...[
          const SizedBox(height: 6),
          Text(
            strings.tr(
              'Nivel de desenfoque: ${blurSigma.round()} px',
              'Blur level: ${blurSigma.round()} px',
            ),
          ),
          Slider(
            value: blurSigma,
            min: 4,
            max: 18,
            onChanged: (v) => _editDraft((c) => c.copyWith(playerBlurSigma: v)),
          ),
        ],
      ],
    );
  }

  Widget _buildPlayerTab() {
    final strings = ref.watch(appStringsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          strings.tr('Diseños del reproductor', 'Player layouts'),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final style in PlayerDesignStyle.curatedStyles)
              ChoiceChip(
                label: Text(strings.translate(style.label)),
                selected: _draft.playerDesign == style,
                onSelected: (_) =>
                    _editDraft((c) => c.copyWith(playerDesign: style)),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          strings.tr(
            'Cambio de canción por desplazamiento',
            'Swipe to change song',
          ),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final mode in PlayerScrollNavigationMode.values)
              ChoiceChip(
                label: Text(strings.translate(mode.label)),
                selected: _draft.playerScrollMode == mode,
                onSelected: (_) =>
                    _editDraft((c) => c.copyWith(playerScrollMode: mode)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            strings.tr(
              'Tocar portada oculta/muestra controles',
              'Tap cover to hide/show controls',
            ),
          ),
          value: _draft.tapCoverTogglesControls,
          onChanged: (v) =>
              _editDraft((c) => c.copyWith(tapCoverTogglesControls: v)),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const VisualizerStudioScreen(),
            ),
          ),
          icon: const Icon(Icons.graphic_eq_rounded),
          label: Text(
            strings.tr(
              'Configurar visualizadores musicales',
              'Configure music visualizers',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLibraryTab() {
    final strings = ref.watch(appStringsProvider);
    final config = _draft.viewForSection(_selectedLibrarySection);
    void updateConfig(SectionViewConfig next) {
      final map = Map<LibrarySectionKey, SectionViewConfig>.of(
        _draft.sectionViews,
      );
      map[_selectedLibrarySection] = next;
      _editDraft((c) => c.copyWith(sectionViews: map));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          strings.tr('Sección a configurar', 'Section to configure'),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final key in LibrarySectionKey.values)
              ChoiceChip(
                label: Text(strings.translate(key.label)),
                selected: _selectedLibrarySection == key,
                onSelected: (_) =>
                    setState(() => _selectedLibrarySection = key),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          strings.tr('Estilos de visualización', 'View styles'),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final style in LibraryViewStyle.curatedStyles)
              ChoiceChip(
                label: Text(strings.translate(style.label)),
                selected: config.style == style,
                onSelected: (_) => updateConfig(config.copyWith(style: style)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (config.style.isGridLike) ...[
          Text(
            strings.tr(
              'Columnas en cuadrícula: ${config.columns}',
              'Grid columns: ${config.columns}',
            ),
          ),
          Slider(
            value: config.columns.toDouble().clamp(2, 4),
            min: 2,
            max: 4,
            divisions: 2,
            onChanged: (v) => updateConfig(config.copyWith(columns: v.round())),
          ),
        ] else ...[
          Text(
            strings.tr(
              'Tamaño de portada en lista: ${config.coverSize.round()} px',
              'List cover size: ${config.coverSize.round()} px',
            ),
          ),
          Slider(
            value: config.coverSize.clamp(38, 72),
            min: 38,
            max: 72,
            onChanged: (v) => updateConfig(config.copyWith(coverSize: v)),
          ),
        ],
        Text(
          strings.tr(
            'Redondeado de portadas: ${config.coverRadius.round()} px',
            'Cover corner radius: ${config.coverRadius.round()} px',
          ),
        ),
        Slider(
          value: config.coverRadius.clamp(0, 20),
          min: 0,
          max: 20,
          onChanged: (v) => updateConfig(config.copyWith(coverRadius: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.tr('Mostrar nombres', 'Show titles')),
          value: config.showTitle,
          onChanged: (v) => updateConfig(config.copyWith(showTitle: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.tr('Mostrar artistas', 'Show artists')),
          value: config.showArtist,
          onChanged: (v) => updateConfig(config.copyWith(showArtist: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.tr('Mostrar duración', 'Show duration')),
          value: config.showDuration,
          onChanged: (v) => updateConfig(config.copyWith(showDuration: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            strings.tr('Mostrar indicador de favoritos', 'Show favorite badge'),
          ),
          value: config.showFavoriteBadge,
          onChanged: (v) => updateConfig(config.copyWith(showFavoriteBadge: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.tr('Densidad compacta', 'Compact density')),
          value: config.compactDensity,
          onChanged: (v) => updateConfig(config.copyWith(compactDensity: v)),
        ),
      ],
    );
  }

  Widget _buildAnimationsTab() {
    final strings = ref.watch(appStringsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.animation_rounded),
            title: Text(
              strings.tr(
                'Efectos de movimiento fluidos',
                'Smooth motion effects',
              ),
            ),
            subtitle: Text(
              '${strings.tr('Cambio de canción', 'Track change')}: '
              '${strings.translate(_draft.motion.trackChangeEffect.label)} · '
              '${strings.tr('Biblioteca', 'Library')}: '
              '${strings.translate(_draft.motion.libraryEffect.label)}',
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const MotionGalleryScreen(),
                ),
              );
              if (mounted) {
                setState(() {
                  _draft = ref.read(activePersonalizationProvider);
                });
              }
            },
          ),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            strings.tr(
              'Reducir animaciones y efectos pesados',
              'Reduce animations and heavy effects',
            ),
          ),
          subtitle: Text(
            strings.tr(
              'Desactiva desenfoques, sombras y transiciones continuas para máxima fluidez',
              'Disables blurs, shadows, and continuous transitions for maximum smoothness',
            ),
          ),
          value: _draft.reduceHeavyEffects,
          onChanged: (v) => _editDraft(
            (c) => c.copyWith(performanceMode: v, batterySaverMode: v),
          ),
        ),
      ],
    );
  }

  Widget _buildTypographyTab() {
    final strings = ref.watch(appStringsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          strings.tr(
            'Escala tipográfica: ${(_draft.fontScale * 100).round()}%',
            'Font scale: ${(_draft.fontScale * 100).round()}%',
          ),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Slider(
          value: _draft.fontScale,
          min: 0.85,
          max: 1.25,
          divisions: 8,
          label: '${(_draft.fontScale * 100).round()}%',
          onChanged: (v) => _editDraft((c) => c.copyWith(fontScale: v)),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.tr(
                    'Título de canción de ejemplo',
                    'Sample song title',
                  ),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 16 * _draft.fontScale,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.tr('Artista · Álbum · 3:42', 'Artist · Album · 3:42'),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(fontSize: 13 * _draft.fontScale),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBatteryTab() {
    final strings = ref.watch(appStringsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            strings.tr(
              'Modo ahorro de batería y rendimiento',
              'Battery saver & performance mode',
            ),
          ),
          subtitle: Text(
            strings.tr(
              'Detiene visualizadores, desenfoques de fondo, discos giratorios y sombras',
              'Stops visualizers, background blurs, spinning discs, and shadows',
            ),
          ),
          value: _draft.reduceHeavyEffects,
          onChanged: (v) => _editDraft(
            (c) => c.copyWith(performanceMode: v, batterySaverMode: v),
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
                    'Perfil rápido: máxima autonomía',
                    'Quick profile: maximum battery life',
                  ),
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.tr(
                    'Activa tema AMOLED negro puro, desactiva desenfoques, visualizador y animaciones pesadas.',
                    'Enables pure black AMOLED theme, disables blurs, visualizer, and heavy animations.',
                  ),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.tonalIcon(
                  onPressed: () => _editDraft(
                    (c) => c.copyWith(
                      themePreset: ThemePresetId.amoled,
                      useDynamicCoverColors: false,
                      playerBlurBackground: false,
                      performanceMode: true,
                      batterySaverMode: true,
                      visualizer: c.visualizer.copyWith(
                        enabled: false,
                        behindCover: false,
                      ),
                      motion: c.motion.copyWith(
                        libraryEffect: ScrollEffectType.none,
                        homeEffect: ScrollEffectType.none,
                        trackChangeEffect: ScrollEffectType.minimal,
                        playerOpenEffect: ScrollEffectType.fade,
                        navigationEffect: ScrollEffectType.none,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.battery_saver_rounded),
                  label: Text(
                    strings.tr(
                      'Aplicar perfil de máxima batería',
                      'Apply maximum battery profile',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniPlayerTab() {
    final strings = ref.watch(appStringsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          strings.tr('Estilos de mini reproductor', 'Mini player styles'),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final style in MiniPlayerStyle.curatedStyles)
              ChoiceChip(
                label: Text(strings.translate(style.label)),
                selected: _draft.miniPlayerStyle == style,
                onSelected: (_) =>
                    _editDraft((c) => c.copyWith(miniPlayerStyle: style)),
              ),
          ],
        ),
      ],
    );
  }

  Widget _buildNavigationTab() {
    final strings = ref.watch(appStringsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          strings.tr(
            'Pestaña inicial al abrir Reddy Music',
            'Startup tab when opening Reddy Music',
          ),
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          segments: [
            ButtonSegment(value: 0, label: Text(strings.tr('Inicio', 'Home'))),
            ButtonSegment(
              value: 1,
              label: Text(strings.tr('Buscar', 'Search')),
            ),
            ButtonSegment(
              value: 2,
              label: Text(strings.tr('Biblioteca', 'Library')),
            ),
            ButtonSegment(
              value: 3,
              label: Text(strings.tr('Favoritos', 'Favorites')),
            ),
          ],
          selected: {_draft.initialTabIndex.clamp(0, 3)},
          onSelectionChanged: (sel) =>
              _editDraft((c) => c.copyWith(initialTabIndex: sel.first)),
        ),
      ],
    );
  }

  Widget _buildHomeTab() {
    final strings = ref.watch(appStringsProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            strings.tr(
              'Tarjetas compactas en pantalla de inicio',
              'Compact cards on home screen',
            ),
          ),
          value: _draft.homeCompactCards,
          onChanged: (v) => _editDraft((c) => c.copyWith(homeCompactCards: v)),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () => showHomeCustomizeSheet(context),
          icon: const Icon(Icons.reorder_rounded),
          label: Text(
            strings.tr(
              'Reordenar y ocultar secciones de Inicio',
              'Reorder and hide Home sections',
            ),
          ),
        ),
      ],
    );
  }
}

class _LiveThemePreviewCard extends ConsumerWidget {
  const _LiveThemePreviewCard({required this.draft, required this.dirty});

  final AppPersonalization draft;
  final bool dirty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tokens = ReddyColorTokens.of(context);
    final strings = ref.watch(appStringsProvider);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cs.outlineVariant.withAlpha(110)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${strings.tr('Vista previa en vivo', 'Live preview')} · ${strings.translate(draft.themePreset.label)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (dirty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: cs.primary.withAlpha(32),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    strings.tr('Sin guardar', 'Unsaved'),
                    style: TextStyle(
                      color: cs.primary,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: tokens.miniPlayerSurface,
              borderRadius: BorderRadius.circular(
                draft.miniPlayerStyle == MiniPlayerStyle.capsule ? 999 : 10,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: cs.primary,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Icon(
                    Icons.music_note_rounded,
                    color: cs.onPrimary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        strings.tr(
                          'Vista previa de Reddy Music',
                          'Reddy Music Preview',
                        ),
                        style: TextStyle(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '${strings.translate(draft.playerDesign.label)} · ${strings.translate(draft.miniPlayerStyle.label)}',
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.favorite_rounded,
                  color: tokens.favoriteColor,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.play_arrow_rounded,
                  color: tokens.buttonColor,
                  size: 22,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: 0.62,
              minHeight: 3,
              valueColor: AlwaysStoppedAnimation<Color>(tokens.progressBar),
              backgroundColor: cs.outlineVariant.withAlpha(70),
            ),
          ),
        ],
      ),
    );
  }
}
