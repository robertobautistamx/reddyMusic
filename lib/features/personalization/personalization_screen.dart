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
    await ref.read(personalizationProvider.notifier).replaceAll(_draft);
    if (!mounted) return;
    setState(() => _dirty = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Personalización guardada.'),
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
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Guardar tema personalizado'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Nombre del tema',
            hintText: 'Ej. Noche Esmeralda',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Guardar'),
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
          content: Text('Tema “$name” guardado en tu colección.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _exportThemeJson() async {
    final jsonContent = _draft.exportThemeJson(_draft.themePreset.label);
    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'Exportar tema de Reddy Music',
      fileName: 'reddy_theme_${_draft.themePreset.name}.json',
      bytes: Uint8List.fromList(utf8.encode(jsonContent)),
      mimeType: 'application/json',
    );
    if (savedUri == null) return;

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tema exportado correctamente.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _importThemeJson() async {
    final picked = await FilePicker.pickFiles(
      dialogTitle: 'Importar archivo de tema (.json)',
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
            'El archivo de tema supera el límite permitido (256 KB).',
          );
        }
        raw = await localFile.readAsString();
      } else {
        final bytes = await file.readAsBytes();
        if (bytes.length > PersonalizationNotifier.maxThemeJsonBytes) {
          throw const FormatException(
            'El archivo de tema supera el límite permitido (256 KB).',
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
          content: Text('Tema “$name” importado y aplicado.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error al importar tema: $e'),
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

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personalización'),
        actions: [
          if (_dirty)
            IconButton(
              tooltip: 'Cancelar cambios',
              onPressed: _cancelChanges,
              icon: const Icon(Icons.close_rounded),
            ),
          IconButton(
            tooltip: 'Restaurar predeterminados',
            onPressed: _restoreDefaults,
            icon: const Icon(Icons.restore_rounded),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: FilledButton(
              onPressed: _dirty ? _saveChanges : null,
              child: const Text('Guardar'),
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
            tabs: const [
              Tab(text: 'Temas'),
              Tab(text: 'Colores'),
              Tab(text: 'Fondos'),
              Tab(text: 'Reproductor'),
              Tab(text: 'Biblioteca'),
              Tab(text: 'Animaciones'),
              Tab(text: 'Tipografía'),
              Tab(text: 'Batería'),
              Tab(text: 'Mini reproductor'),
              Tab(text: 'Navegación'),
              Tab(text: 'Inicio'),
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
              label: const Text('Guardar tema con nombre'),
            ),
            OutlinedButton.icon(
              onPressed: _exportThemeJson,
              icon: const Icon(Icons.upload_file_outlined, size: 18),
              label: const Text('Exportar .JSON'),
            ),
            OutlinedButton.icon(
              onPressed: _importThemeJson,
              icon: const Icon(Icons.file_open_outlined, size: 18),
              label: const Text('Importar .JSON'),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          '15 temas predeterminados',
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
                        preset.label,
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
            'Tus temas guardados',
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
                tooltip: 'Eliminar tema',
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
            label: 'Color principal',
            value: roles.primary,
            fallback: cs.primary,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearPrimary: true)
                : r.copyWith(primary: v),
          ),
          (
            label: 'Color secundario',
            value: roles.secondary,
            fallback: cs.secondary,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearSecondary: true)
                : r.copyWith(secondary: v),
          ),
          (
            label: 'Color de fondo',
            value: roles.background,
            fallback: cs.surface,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearBackground: true)
                : r.copyWith(background: v),
          ),
          (
            label: 'Color de botones',
            value: roles.button,
            fallback: tokens.buttonColor,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearButton: true)
                : r.copyWith(button: v),
          ),
          (
            label: 'Color de iconos',
            value: roles.icon,
            fallback: tokens.iconColor,
            allowAlpha: false,
            apply: (r, v) =>
                v == null ? r.copyWith(clearIcon: true) : r.copyWith(icon: v),
          ),
          (
            label: 'Color de textos',
            value: roles.text,
            fallback: cs.onSurface,
            allowAlpha: false,
            apply: (r, v) =>
                v == null ? r.copyWith(clearText: true) : r.copyWith(text: v),
          ),
          (
            label: 'Barra de progreso',
            value: roles.progressBar,
            fallback: tokens.progressBar,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearProgressBar: true)
                : r.copyWith(progressBar: v),
          ),
          (
            label: 'Fondo del mini reproductor',
            value: roles.miniPlayer,
            fallback: tokens.miniPlayerSurface,
            allowAlpha: true,
            apply: (r, v) => v == null
                ? r.copyWith(clearMiniPlayer: true)
                : r.copyWith(miniPlayer: v),
          ),
          (
            label: 'Barra de navegación',
            value: roles.navigation,
            fallback: tokens.navigationSurface,
            allowAlpha: true,
            apply: (r, v) => v == null
                ? r.copyWith(clearNavigation: true)
                : r.copyWith(navigation: v),
          ),
          (
            label: 'Color de favoritos',
            value: roles.favorite,
            fallback: tokens.favoriteColor,
            allowAlpha: false,
            apply: (r, v) => v == null
                ? r.copyWith(clearFavorite: true)
                : r.copyWith(favorite: v),
          ),
          (
            label: 'Elementos seleccionados',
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
              label: const Text('Limpiar personalizaciones de color'),
            ),
          ),
        for (final item in roleItems)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(item.label),
            subtitle: Text(
              item.value != null
                  ? '#${(item.value! & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}'
                  : 'Automático del tema',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (item.value != null)
                  IconButton(
                    tooltip: 'Restablecer rol',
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
    final blurSigma = _draft.playerBlurSigma.clamp(4.0, 18.0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Colores dinámicos de la portada'),
          subtitle: const Text(
            'Extrae tonos armónicos y contraste WCAG de la canción actual',
          ),
          value: _draft.useDynamicCoverColors,
          onChanged: (v) =>
              _editDraft((c) => c.copyWith(useDynamicCoverColors: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Fondo desenfocado en el reproductor'),
          subtitle: const Text(
            'Opcional: añade portada difuminada (desactívalo para ahorrar batería)',
          ),
          value: _draft.playerBlurBackground,
          onChanged: (v) =>
              _editDraft((c) => c.copyWith(playerBlurBackground: v)),
        ),
        if (_draft.playerBlurBackground) ...[
          const SizedBox(height: 6),
          Text('Nivel de desenfoque: ${blurSigma.round()} px'),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Diseños del reproductor',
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
                label: Text(style.label),
                selected: _draft.playerDesign == style,
                onSelected: (_) =>
                    _editDraft((c) => c.copyWith(playerDesign: style)),
              ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          'Cambio de canción por desplazamiento',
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
                label: Text(mode.label),
                selected: _draft.playerScrollMode == mode,
                onSelected: (_) =>
                    _editDraft((c) => c.copyWith(playerScrollMode: mode)),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Tocar portada oculta/muestra controles'),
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
          label: const Text('Configurar visualizadores musicales'),
        ),
      ],
    );
  }

  Widget _buildLibraryTab() {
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
          'Sección a configurar',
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
                label: Text(key.label),
                selected: _selectedLibrarySection == key,
                onSelected: (_) =>
                    setState(() => _selectedLibrarySection = key),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'Estilos de visualización',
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
                label: Text(style.label),
                selected: config.style == style,
                onSelected: (_) => updateConfig(config.copyWith(style: style)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        if (config.style.isGridLike) ...[
          Text('Columnas en cuadrícula: ${config.columns}'),
          Slider(
            value: config.columns.toDouble().clamp(2, 4),
            min: 2,
            max: 4,
            divisions: 2,
            onChanged: (v) => updateConfig(config.copyWith(columns: v.round())),
          ),
        ] else ...[
          Text('Tamaño de portada en lista: ${config.coverSize.round()} px'),
          Slider(
            value: config.coverSize.clamp(38, 72),
            min: 38,
            max: 72,
            onChanged: (v) => updateConfig(config.copyWith(coverSize: v)),
          ),
        ],
        Text('Redondeado de portadas: ${config.coverRadius.round()} px'),
        Slider(
          value: config.coverRadius.clamp(0, 20),
          min: 0,
          max: 20,
          onChanged: (v) => updateConfig(config.copyWith(coverRadius: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar nombres'),
          value: config.showTitle,
          onChanged: (v) => updateConfig(config.copyWith(showTitle: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar artistas'),
          value: config.showArtist,
          onChanged: (v) => updateConfig(config.copyWith(showArtist: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar duración'),
          value: config.showDuration,
          onChanged: (v) => updateConfig(config.copyWith(showDuration: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Mostrar indicador de favoritos'),
          value: config.showFavoriteBadge,
          onChanged: (v) => updateConfig(config.copyWith(showFavoriteBadge: v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Densidad compacta'),
          value: config.compactDensity,
          onChanged: (v) => updateConfig(config.copyWith(compactDensity: v)),
        ),
      ],
    );
  }

  Widget _buildAnimationsTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.animation_rounded),
            title: const Text('Efectos de movimiento fluidos'),
            subtitle: Text(
              'Cambio de canción: ${_draft.motion.trackChangeEffect.label} · '
              'Biblioteca: ${_draft.motion.libraryEffect.label}',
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
          title: const Text('Reducir animaciones y efectos pesados'),
          subtitle: const Text(
            'Desactiva desenfoques, sombras y transiciones continuas para máxima fluidez',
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Escala tipográfica: ${(_draft.fontScale * 100).round()}%',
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
                  'Título de canción de ejemplo',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 16 * _draft.fontScale,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Artista · Álbum · 3:42',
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Modo ahorro de batería y rendimiento'),
          subtitle: const Text(
            'Detiene visualizadores, desenfoques de fondo, discos giratorios y sombras',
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
                  'Perfil rápido: máxima autonomía',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Activa tema AMOLED negro puro, desactiva desenfoques, visualizador y animaciones pesadas.',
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
                  label: const Text('Aplicar perfil de máxima batería'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMiniPlayerTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Estilos de mini reproductor',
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
                label: Text(style.label),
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
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        Text(
          'Pestaña inicial al abrir Reddy Music',
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 0, label: Text('Inicio')),
            ButtonSegment(value: 1, label: Text('Buscar')),
            ButtonSegment(value: 2, label: Text('Biblioteca')),
            ButtonSegment(value: 3, label: Text('Favoritos')),
          ],
          selected: {_draft.initialTabIndex.clamp(0, 3)},
          onSelectionChanged: (sel) =>
              _editDraft((c) => c.copyWith(initialTabIndex: sel.first)),
        ),
      ],
    );
  }

  Widget _buildHomeTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Tarjetas compactas en pantalla de inicio'),
          value: _draft.homeCompactCards,
          onChanged: (v) => _editDraft((c) => c.copyWith(homeCompactCards: v)),
        ),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () => showHomeCustomizeSheet(context),
          icon: const Icon(Icons.reorder_rounded),
          label: const Text('Reordenar y ocultar secciones de Inicio'),
        ),
      ],
    );
  }
}

class _LiveThemePreviewCard extends StatelessWidget {
  const _LiveThemePreviewCard({required this.draft, required this.dirty});

  final AppPersonalization draft;
  final bool dirty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final tokens = ReddyColorTokens.of(context);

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
                  'Vista previa en vivo · ${draft.themePreset.label}',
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
                    'Sin guardar',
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
                        'Reddy Music Preview',
                        style: TextStyle(
                          color: cs.onSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '${draft.playerDesign.label} · ${draft.miniPlayerStyle.label}',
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
