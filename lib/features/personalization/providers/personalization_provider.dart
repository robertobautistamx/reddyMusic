import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/database/database_provider.dart';
import '../../../core/localization/app_strings.dart';
import '../models/personalization_models.dart';

const String _kPersonalizationSettingKey = 'app_personalization_v1';

/// Controlador central de personalización (Riverpod 3) con persistencia SQLite.
class PersonalizationNotifier extends AsyncNotifier<AppPersonalization> {
  @override
  Future<AppPersonalization> build() async {
    final settingsDao = ref.watch(settingsDaoProvider);
    final raw = await settingsDao.getValue(_kPersonalizationSettingKey);
    if (raw == null || raw.isEmpty) {
      // Primera apertura: respetamos el tema guardado de Fase 1 si ya existía.
      final legacyTheme = await settingsDao.getValue('theme_mode');
      final preset = switch (legacyTheme) {
        'light' => ThemePresetId.light,
        'dark' => ThemePresetId.elegantDark,
        'system' => ThemePresetId.system,
        _ => ThemePresetId.elegantDark,
      };
      return AppPersonalization(themePreset: preset);
    }
    return AppPersonalization.fromJsonString(raw);
  }

  AppPersonalization get current =>
      state.asData?.value ?? const AppPersonalization();

  /// Actualiza y persiste la configuración completa en SQLite.
  Future<void> modify(
    AppPersonalization Function(AppPersonalization current) transform,
  ) async {
    final next = transform(current);
    state = AsyncData(next);
    await ref
        .read(settingsDaoProvider)
        .setValue(_kPersonalizationSettingKey, next.toJsonString());
  }

  Future<void> replaceAll(AppPersonalization next) async {
    state = AsyncData(next);
    await ref
        .read(settingsDaoProvider)
        .setValue(_kPersonalizationSettingKey, next.toJsonString());
  }

  Future<void> resetToDefaults() async {
    const defaults = AppPersonalization(onboardingCompleted: true);
    await replaceAll(defaults);
  }

  /// Registra un color reciente y actualiza un rol de color.
  Future<void> rememberColor(int colorValue) async {
    await modify((c) {
      final updated = [
        colorValue,
        for (final v in c.recentColors)
          if (v != colorValue) v,
      ].take(12).toList();
      return c.copyWith(recentColors: updated);
    });
  }

  Future<void> toggleFavoriteColor(int colorValue) async {
    await modify((c) {
      final favs = List<int>.of(c.favoriteColors);
      if (favs.contains(colorValue)) {
        favs.remove(colorValue);
      } else {
        favs.insert(0, colorValue);
      }
      return c.copyWith(favoriteColors: favs.take(16).toList());
    });
  }

  Future<void> updateSectionView(
    LibrarySectionKey section,
    SectionViewConfig config,
  ) async {
    await modify((c) {
      final nextMap = Map<LibrarySectionKey, SectionViewConfig>.of(
        c.sectionViews,
      );
      nextMap[section] = config;
      return c.copyWith(sectionViews: nextMap);
    });
  }

  /// Alterna rápidamente entre lista clásica y cuadrícula adaptable para una sección.
  Future<void> toggleSectionListGrid(LibrarySectionKey section) async {
    final view = current.viewForSection(section);
    final nextStyle = view.style.isGridLike
        ? LibraryViewStyle.classicList
        : LibraryViewStyle.adaptiveGrid;
    await updateSectionView(section, view.copyWith(style: nextStyle));
  }

  static const int maxThemeJsonBytes = 256 * 1024;

  Future<String> importThemeJson(String jsonText) async {
    if (jsonText.isEmpty || jsonText.length > maxThemeJsonBytes) {
      throw const FormatException(
        'El archivo de tema está vacío o supera el tamaño máximo permitido (256 KB).',
      );
    }
    final decoded = jsonDecode(jsonText);
    if (decoded is! Map<String, dynamic> ||
        decoded['type'] != 'reddy_music_theme') {
      throw const FormatException(
        'El archivo no tiene el formato válido de tema de Reddy Music.',
      );
    }

    final preset = ThemePresetId.fromName(decoded['themePreset'] as String?);
    final rawRoles = decoded['colorRoles'];
    final roles = CustomColorRoles.fromJson(
      rawRoles is Map<String, dynamic> ? rawRoles : null,
    );
    final useDynamic = (decoded['useDynamicCoverColors'] as bool?) ?? true;
    final blurBg = (decoded['playerBlurBackground'] as bool?) ?? true;
    final blurSigma = ((decoded['playerBlurSigma'] as num?)?.toDouble() ?? 24.0)
        .clamp(0.0, 40.0);
    final rawName = (decoded['name'] as String?)?.trim();
    final name = (rawName != null && rawName.length > 80)
        ? rawName.substring(0, 80)
        : rawName;

    await modify(
      (c) => c.copyWith(
        themePreset: preset,
        colorRoles: roles,
        useDynamicCoverColors: useDynamic,
        playerBlurBackground: blurBg,
        playerBlurSigma: blurSigma,
      ),
    );
    return (name != null && name.isNotEmpty) ? name : preset.label;
  }
}

final personalizationProvider =
    AsyncNotifierProvider<PersonalizationNotifier, AppPersonalization>(
      PersonalizationNotifier.new,
    );

/// Selector síncrono conveniente de [AppPersonalization].
final activePersonalizationProvider = Provider<AppPersonalization>((ref) {
  return ref
      .watch(personalizationProvider)
      .maybeWhen(data: (v) => v, orElse: () => const AppPersonalization());
});

/// Provider del diccionario de traducciones activo (ES / EN).
final appStringsProvider = Provider<AppStrings>((ref) {
  final lang = ref.watch(
    activePersonalizationProvider.select((p) => p.language),
  );
  return AppStrings(lang);
});

/// Stream reactivo con los temas personalizados guardados en SQLite.
final savedCustomThemesProvider = StreamProvider<List<CustomTheme>>((ref) {
  return ref.watch(customThemesDaoProvider).watchAll();
});
