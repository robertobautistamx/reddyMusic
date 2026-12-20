import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../features/personalization/models/personalization_models.dart';
import 'cover_palette_service.dart';

abstract final class AppTokens {
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const double radiusSharp = 6;
  static const double radiusCover = 10;
  static const double radiusSurface = 14;
  static const double radiusSheet = 20;
}

class ReddyColorTokens extends ThemeExtension<ReddyColorTokens> {
  const ReddyColorTokens({
    required this.progressBar,
    required this.miniPlayerSurface,
    required this.navigationSurface,
    required this.favoriteColor,
    required this.selectedColor,
    required this.buttonColor,
    required this.iconColor,
  });

  final Color progressBar;
  final Color miniPlayerSurface;
  final Color navigationSurface;
  final Color favoriteColor;
  final Color selectedColor;
  final Color buttonColor;
  final Color iconColor;

  @override
  ReddyColorTokens copyWith({
    Color? progressBar,
    Color? miniPlayerSurface,
    Color? navigationSurface,
    Color? favoriteColor,
    Color? selectedColor,
    Color? buttonColor,
    Color? iconColor,
  }) {
    return ReddyColorTokens(
      progressBar: progressBar ?? this.progressBar,
      miniPlayerSurface: miniPlayerSurface ?? this.miniPlayerSurface,
      navigationSurface: navigationSurface ?? this.navigationSurface,
      favoriteColor: favoriteColor ?? this.favoriteColor,
      selectedColor: selectedColor ?? this.selectedColor,
      buttonColor: buttonColor ?? this.buttonColor,
      iconColor: iconColor ?? this.iconColor,
    );
  }

  @override
  ReddyColorTokens lerp(ThemeExtension<ReddyColorTokens>? other, double t) {
    if (other is! ReddyColorTokens) return this;
    return ReddyColorTokens(
      progressBar: Color.lerp(progressBar, other.progressBar, t)!,
      miniPlayerSurface: Color.lerp(
        miniPlayerSurface,
        other.miniPlayerSurface,
        t,
      )!,
      navigationSurface: Color.lerp(
        navigationSurface,
        other.navigationSurface,
        t,
      )!,
      favoriteColor: Color.lerp(favoriteColor, other.favoriteColor, t)!,
      selectedColor: Color.lerp(selectedColor, other.selectedColor, t)!,
      buttonColor: Color.lerp(buttonColor, other.buttonColor, t)!,
      iconColor: Color.lerp(iconColor, other.iconColor, t)!,
    );
  }

  static ReddyColorTokens of(BuildContext context) {
    final ext = Theme.of(context).extension<ReddyColorTokens>();
    if (ext != null) return ext;
    final cs = Theme.of(context).colorScheme;
    return ReddyColorTokens(
      progressBar: cs.primary,
      miniPlayerSurface: cs.surfaceContainerHigh,
      navigationSurface: cs.surface,
      favoriteColor: cs.primary,
      selectedColor: cs.primaryContainer,
      buttonColor: cs.primary,
      iconColor: cs.onSurfaceVariant,
    );
  }
}

abstract final class AppTheme {
  static const Color brandSeed = Color(0xFFE03E36);

  static ThemeData get light => buildTheme(
    personalization: const AppPersonalization(themePreset: ThemePresetId.light),
    brightnessOverride: Brightness.light,
  );

  static ThemeData get dark => buildTheme(
    personalization: const AppPersonalization(
      themePreset: ThemePresetId.elegantDark,
    ),
    brightnessOverride: Brightness.dark,
  );

  static ThemeData buildTheme({
    required AppPersonalization personalization,
    Brightness? brightnessOverride,
    CoverPalette? dynamicPalette,
  }) {
    final preset = personalization.themePreset;
    final roles = personalization.colorRoles;

    final effectiveBrightness =
        brightnessOverride ??
        (preset == ThemePresetId.system ? Brightness.dark : preset.brightness);

    final useDynamicSeed =
        (preset == ThemePresetId.dynamicCover ||
            personalization.useDynamicCoverColors) &&
        dynamicPalette != null &&
        roles.primary == null;

    final seed = roles.primary != null
        ? Color(roles.primary!)
        : (useDynamicSeed ? dynamicPalette.vibrant : preset.seedColor);

    final baseScheme = ColorScheme.fromSeed(
      seedColor: seed,
      brightness: effectiveBrightness,
    );

    final isAmoled = preset == ThemePresetId.amoled;
    final scaffoldBg = roles.background != null
        ? Color(roles.background!)
        : (effectiveBrightness == Brightness.light
              ? (preset == ThemePresetId.minimalWhite
                    ? Colors.white
                    : (preset == ThemePresetId.pastelPink ||
                              preset == ThemePresetId.lavender
                          ? preset.surfaceBackground
                          : const Color(0xFFF7F6F4)))
              : (isAmoled
                    ? Colors.black
                    : preset.brightness == Brightness.dark
                    ? preset.surfaceBackground
                    : const Color(0xFF101116)));

    final primaryColor = CoverPalette.ensureReadableAccent(
      roles.primary != null ? Color(roles.primary!) : baseScheme.primary,
      scaffoldBg,
    );
    final secondaryColor = roles.secondary != null
        ? Color(roles.secondary!)
        : baseScheme.secondary;
    final onSurfaceColor = roles.text != null
        ? Color(roles.text!)
        : CoverPalette.bestOnColor(scaffoldBg);

    final surfaceCard = effectiveBrightness == Brightness.dark
        ? (isAmoled
              ? const Color(0xFF0A0A0D)
              : Color.alphaBlend(Colors.white.withAlpha(11), scaffoldBg))
        : (preset == ThemePresetId.minimalWhite
              ? const Color(0xFFF6F6F8)
              : Colors.white);

    final colorScheme = baseScheme.copyWith(
      primary: primaryColor,
      onPrimary: CoverPalette.bestOnColor(primaryColor),
      secondary: secondaryColor,
      surface: scaffoldBg,
      onSurface: onSurfaceColor,
      surfaceContainerLow: surfaceCard,
      surfaceContainerHigh: effectiveBrightness == Brightness.dark
          ? (isAmoled
                ? const Color(0xFF111116)
                : Color.alphaBlend(Colors.white.withAlpha(20), scaffoldBg))
          : Color.alphaBlend(Colors.black.withAlpha(7), surfaceCard),
    );

    final progressBarColor = roles.progressBar != null
        ? Color(roles.progressBar!)
        : primaryColor;
    final miniPlayerColor = roles.miniPlayer != null
        ? Color(roles.miniPlayer!)
        : colorScheme.surfaceContainerHigh;
    final navColor = roles.navigation != null
        ? Color(roles.navigation!)
        : (effectiveBrightness == Brightness.dark
              ? (isAmoled
                    ? const Color(0xFF07070A)
                    : Color.alphaBlend(Colors.white.withAlpha(10), scaffoldBg))
              : Colors.white);
    final favoriteColor = roles.favorite != null
        ? Color(roles.favorite!)
        : primaryColor;
    final selectedColor = roles.selected != null
        ? Color(roles.selected!)
        : primaryColor.withAlpha(36);
    final buttonColor = roles.button != null
        ? Color(roles.button!)
        : primaryColor;
    final iconColor = roles.icon != null
        ? Color(roles.icon!)
        : colorScheme.onSurfaceVariant;

    final tokens = ReddyColorTokens(
      progressBar: progressBarColor,
      miniPlayerSurface: miniPlayerColor,
      navigationSurface: navColor,
      favoriteColor: favoriteColor,
      selectedColor: selectedColor,
      buttonColor: buttonColor,
      iconColor: iconColor,
    );

    final fontFamily = GoogleFonts.plusJakartaSans().fontFamily;
    final baseTheme = ThemeData(
      useMaterial3: true,
      brightness: effectiveBrightness,
      colorScheme: colorScheme,
    );
    final jakartaBase = baseTheme.textTheme.apply(
      fontFamily: fontFamily,
      bodyColor: onSurfaceColor,
      displayColor: onSurfaceColor,
    );
    final textTheme = jakartaBase.copyWith(
      headlineMedium: jakartaBase.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
        height: 1.2,
      ),
      titleLarge: jakartaBase.titleLarge?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
        height: 1.25,
      ),
      titleMedium: jakartaBase.titleMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        height: 1.3,
      ),
      titleSmall: jakartaBase.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: -0.1,
      ),
      labelLarge: jakartaBase.labelLarge?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.0,
      ),
      labelMedium: jakartaBase.labelMedium?.copyWith(
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: effectiveBrightness,
      colorScheme: colorScheme,
      fontFamily: fontFamily,
      textTheme: textTheme,
      scaffoldBackgroundColor: scaffoldBg,
      extensions: [tokens],
      iconTheme: IconThemeData(color: iconColor),
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: onSurfaceColor,
        titleTextStyle: GoogleFonts.plusJakartaSans(
          color: onSurfaceColor,
          fontSize: 21,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.45,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: surfaceCard,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusSurface),
          side: BorderSide(
            color: colorScheme.outlineVariant.withAlpha(
              effectiveBrightness == Brightness.dark ? 55 : 95,
            ),
          ),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: buttonColor,
          foregroundColor: CoverPalette.bestOnColor(buttonColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: primaryColor,
          side: BorderSide(color: primaryColor.withAlpha(115)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: primaryColor),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: buttonColor,
        foregroundColor: CoverPalette.bestOnColor(buttonColor),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: colorScheme.surfaceContainerLow,
        selectedColor: selectedColor,
        checkmarkColor: primaryColor,
        labelStyle: GoogleFonts.plusJakartaSans(
          color: onSurfaceColor,
          fontSize: 13,
          fontWeight: FontWeight.w500,
        ),
        secondaryLabelStyle: GoogleFonts.plusJakartaSans(
          color: primaryColor,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
        side: BorderSide(color: colorScheme.outlineVariant.withAlpha(90)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return CoverPalette.bestOnColor(primaryColor);
          }
          return colorScheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primaryColor;
          return colorScheme.surfaceContainerHighest;
        }),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: progressBarColor,
        thumbColor: progressBarColor,
        inactiveTrackColor: primaryColor.withAlpha(55),
        overlayColor: primaryColor.withAlpha(32),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: progressBarColor,
        linearTrackColor: primaryColor.withAlpha(40),
        circularTrackColor: primaryColor.withAlpha(30),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: colorScheme.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(color: colorScheme.outlineVariant.withAlpha(70)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: colorScheme.onSurfaceVariant.withAlpha(120),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppTokens.radiusSheet),
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusSurface + 4),
        ),
      ),
      scrollbarTheme: ScrollbarThemeData(
        interactive: true,
        thumbVisibility: const WidgetStatePropertyAll(true),
        radius: const Radius.circular(999),
        crossAxisMargin: 3,
        mainAxisMargin: 4,
        thickness: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.dragged)) return 8.0;
          if (states.contains(WidgetState.hovered)) return 6.5;
          return 4.5;
        }),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.dragged)) return primaryColor;
          if (states.contains(WidgetState.hovered)) {
            return primaryColor.withAlpha(220);
          }
          return primaryColor.withAlpha(165);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.dragged) ||
              states.contains(WidgetState.hovered)) {
            return primaryColor.withAlpha(32);
          }
          return primaryColor.withAlpha(18);
        }),
        trackBorderColor: const WidgetStatePropertyAll(Colors.transparent),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: navColor,
        height: 66,
        elevation: 0,
        indicatorColor: selectedColor,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: isSelected ? primaryColor : iconColor,
            size: 23,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return GoogleFonts.plusJakartaSans(
            color: isSelected ? primaryColor : colorScheme.onSurfaceVariant,
            fontSize: 11.5,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            letterSpacing: -0.1,
          );
        }),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: navColor,
        indicatorColor: selectedColor,
        selectedIconTheme: IconThemeData(color: primaryColor),
        unselectedIconTheme: IconThemeData(color: iconColor),
        selectedLabelTextStyle: GoogleFonts.plusJakartaSans(
          color: primaryColor,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.1,
        ),
        unselectedLabelTextStyle: GoogleFonts.plusJakartaSans(
          color: colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
          letterSpacing: -0.1,
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant.withAlpha(
          effectiveBrightness == Brightness.dark ? 50 : 85,
        ),
        thickness: 1,
      ),
    );
  }
}
