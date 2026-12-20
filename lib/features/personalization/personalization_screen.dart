import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import 'models/personalization_models.dart';
import 'providers/personalization_provider.dart';

class PersonalizationScreen extends ConsumerStatefulWidget {
  const PersonalizationScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  ConsumerState<PersonalizationScreen> createState() =>
      _PersonalizationScreenState();
}

class _PersonalizationScreenState extends ConsumerState<PersonalizationScreen> {
  late AppPersonalization _draft;
  bool _dirty = false;

  @override
  void initState() {
    super.initState();
    _draft = ref.read(activePersonalizationProvider);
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
          strings.tr('Colores guardados.', 'Colors saved.'),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final previewTheme = AppTheme.buildTheme(personalization: _draft);

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.tr('Personalización', 'Personalization')),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: Align(
            alignment: Alignment.bottomCenter,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _dirty ? _saveChanges : null,
                  child: Text(strings.tr('Guardar', 'Save')),
                ),
              ),
            ),
          ),
        ),
      ),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              // Vista previa en vivo compacta
              Theme(
                data: previewTheme,
                child: _LiveThemePreviewCard(draft: _draft, dirty: _dirty),
              ),
              const SizedBox(height: 24),

              // Galería limpia de paletas con muestras circulares bicolor
              Text(
                strings.tr('Paletas de color', 'Color palettes'),
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 14,
                runSpacing: 16,
                children: [
                  for (final preset in ThemePresetId.values)
                    _PaletteSwatchItem(
                      preset: preset,
                      label: strings.translate(preset.label),
                      selected: _draft.themePreset == preset,
                      onTap: () => _editDraft(
                        (c) => c.copyWith(
                          themePreset: preset,
                          colorRoles: const CustomColorRoles(),
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 24),
              Divider(color: cs.outlineVariant.withAlpha(80)),
              const SizedBox(height: 4),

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
                    'Adapta los acentos automáticamente según la carátula en reproducción',
                    'Automatically adapts accents from the playing album artwork',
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
                    'Fondo con portada desenfocada',
                    'Blurred cover background',
                  ),
                ),
                subtitle: Text(
                  strings.tr(
                    'Muestra la portada de la canción actual desenfocada detrás de la app y el reproductor',
                    'Shows the current song cover blurred behind the app and player',
                  ),
                ),
                value: _draft.playerBlurBackground,
                onChanged: (v) =>
                    _editDraft((c) => c.copyWith(playerBlurBackground: v)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaletteSwatchItem extends StatelessWidget {
  const _PaletteSwatchItem({
    required this.preset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final ThemePresetId preset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return SizedBox(
      width: 82,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? preset.seedColor
                        : cs.outlineVariant.withAlpha(70),
                    width: selected ? 2.2 : 1,
                  ),
                ),
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(48, 48),
                        painter: _SplitSwatchPainter(
                          surfaceColor: preset.surfaceBackground,
                          accentColor: preset.seedColor,
                        ),
                      ),
                      if (selected)
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withAlpha(140),
                          ),
                          child: const Icon(
                            Icons.check_rounded,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? cs.onSurface : cs.onSurfaceVariant,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SplitSwatchPainter extends CustomPainter {
  const _SplitSwatchPainter({
    required this.surfaceColor,
    required this.accentColor,
  });

  final Color surfaceColor;
  final Color accentColor;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final surfacePaint = Paint()..color = surfaceColor;
    final accentPaint = Paint()..color = accentColor;

    // Mitad superior izquierda: fondo del tema
    canvas.drawArc(rect, math.pi * 0.75, math.pi, true, surfacePaint);
    // Mitad inferior derecha: acento principal
    canvas.drawArc(rect, -math.pi * 0.25, math.pi, true, accentPaint);
  }

  @override
  bool shouldRepaint(covariant _SplitSwatchPainter oldDelegate) =>
      oldDelegate.surfaceColor != surfaceColor ||
      oldDelegate.accentColor != accentColor;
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
                  strings.translate(draft.themePreset.label),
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
