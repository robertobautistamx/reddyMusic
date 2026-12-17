import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/localization/app_strings.dart';

enum ThemePresetId {
  elegantDark(
    'Oscuro elegante',
    Brightness.dark,
    Color(0xFFE0483E),
    Color(0xFF101116),
  ),
  light('Claro', Brightness.light, Color(0xFFD63B32), Color(0xFFF6F5F3)),
  amoled(
    'AMOLED negro puro',
    Brightness.dark,
    Color(0xFFE54840),
    Color(0xFF000000),
  ),
  oceanBlue(
    'Azul océano',
    Brightness.dark,
    Color(0xFF2B8CEE),
    Color(0xFF0A1420),
  ),
  deepPurple(
    'Morado profundo',
    Brightness.dark,
    Color(0xFF9C6BFF),
    Color(0xFF120E1D),
  ),
  emerald(
    'Verde esmeralda',
    Brightness.dark,
    Color(0xFF1DB981),
    Color(0xFF0B1714),
  ),
  intenseRed(
    'Rojo intenso',
    Brightness.dark,
    Color(0xFFFF3B4E),
    Color(0xFF160B0E),
  ),
  pastelPink(
    'Rosa pastel',
    Brightness.light,
    Color(0xFFD96B96),
    Color(0xFFFCF4F7),
  ),
  sunsetOrange(
    'Naranja atardecer',
    Brightness.dark,
    Color(0xFFF37A3A),
    Color(0xFF19110D),
  ),
  minimalWhite(
    'Blanco minimalista',
    Brightness.light,
    Color(0xFF202226),
    Color(0xFFFFFFFF),
  ),
  graphiteGray(
    'Gris grafito',
    Brightness.dark,
    Color(0xFF9BA4B5),
    Color(0xFF1A1C20),
  ),
  electricBlue(
    'Azul eléctrico',
    Brightness.dark,
    Color(0xFF3A7BFF),
    Color(0xFF0B1021),
  ),
  lavender('Lavanda', Brightness.light, Color(0xFF7B61FF), Color(0xFFF6F4FD)),
  system(
    'Colores del sistema',
    Brightness.dark,
    Color(0xFFE03E36),
    Color(0xFF111216),
  ),
  dynamicCover(
    'Dinámico de portada',
    Brightness.dark,
    Color(0xFFE03E36),
    Color(0xFF101014),
  );

  const ThemePresetId(
    this.label,
    this.brightness,
    this.seedColor,
    this.surfaceBackground,
  );

  final String label;
  final Brightness brightness;
  final Color seedColor;
  final Color surfaceBackground;

  static ThemePresetId fromName(String? raw) {
    return ThemePresetId.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => ThemePresetId.elegantDark,
    );
  }
}

class CustomColorRoles {
  const CustomColorRoles({
    this.primary,
    this.secondary,
    this.background,
    this.button,
    this.icon,
    this.text,
    this.progressBar,
    this.miniPlayer,
    this.navigation,
    this.favorite,
    this.selected,
  });

  final int? primary;
  final int? secondary;
  final int? background;
  final int? button;
  final int? icon;
  final int? text;
  final int? progressBar;
  final int? miniPlayer;
  final int? navigation;
  final int? favorite;
  final int? selected;

  bool get hasAnyOverride =>
      primary != null ||
      secondary != null ||
      background != null ||
      button != null ||
      icon != null ||
      text != null ||
      progressBar != null ||
      miniPlayer != null ||
      navigation != null ||
      favorite != null ||
      selected != null;

  CustomColorRoles copyWith({
    int? primary,
    bool clearPrimary = false,
    int? secondary,
    bool clearSecondary = false,
    int? background,
    bool clearBackground = false,
    int? button,
    bool clearButton = false,
    int? icon,
    bool clearIcon = false,
    int? text,
    bool clearText = false,
    int? progressBar,
    bool clearProgressBar = false,
    int? miniPlayer,
    bool clearMiniPlayer = false,
    int? navigation,
    bool clearNavigation = false,
    int? favorite,
    bool clearFavorite = false,
    int? selected,
    bool clearSelected = false,
  }) {
    return CustomColorRoles(
      primary: clearPrimary ? null : (primary ?? this.primary),
      secondary: clearSecondary ? null : (secondary ?? this.secondary),
      background: clearBackground ? null : (background ?? this.background),
      button: clearButton ? null : (button ?? this.button),
      icon: clearIcon ? null : (icon ?? this.icon),
      text: clearText ? null : (text ?? this.text),
      progressBar: clearProgressBar ? null : (progressBar ?? this.progressBar),
      miniPlayer: clearMiniPlayer ? null : (miniPlayer ?? this.miniPlayer),
      navigation: clearNavigation ? null : (navigation ?? this.navigation),
      favorite: clearFavorite ? null : (favorite ?? this.favorite),
      selected: clearSelected ? null : (selected ?? this.selected),
    );
  }

  Map<String, dynamic> toJson() => {
    'primary': primary,
    'secondary': secondary,
    'background': background,
    'button': button,
    'icon': icon,
    'text': text,
    'progressBar': progressBar,
    'miniPlayer': miniPlayer,
    'navigation': navigation,
    'favorite': favorite,
    'selected': selected,
  };

  factory CustomColorRoles.fromJson(Map<String, dynamic>? map) {
    if (map == null) return const CustomColorRoles();
    int? readInt(String k) => (map[k] as num?)?.toInt();
    return CustomColorRoles(
      primary: readInt('primary'),
      secondary: readInt('secondary'),
      background: readInt('background'),
      button: readInt('button'),
      icon: readInt('icon'),
      text: readInt('text'),
      progressBar: readInt('progressBar'),
      miniPlayer: readInt('miniPlayer'),
      navigation: readInt('navigation'),
      favorite: readInt('favorite'),
      selected: readInt('selected'),
    );
  }
}

enum LibraryViewStyle {
  classicList('Lista clásica', false),
  compactList('Lista compacta', false),
  extendedList('Lista extendida', false),
  grid2('Cuadrícula 2 col.', true),
  grid3('Cuadrícula 3 col.', true),
  grid4('Cuadrícula 4 col.', true),
  adaptiveGrid('Cuadrícula adaptable', true),
  mosaic('Mosaico', true),
  waterfall('Cascada', true),
  horizontalCarousel('Carrusel horizontal', true),
  largeCovers('Portadas grandes', true),
  vinylCollection('Colección de discos', true),
  coverFlow3d('Cover Flow 3D', true);

  const LibraryViewStyle(this.label, this.isGridLike);
  final String label;
  final bool isGridLike;

  static const List<LibraryViewStyle> curatedStyles = [
    LibraryViewStyle.classicList,
    LibraryViewStyle.compactList,
    LibraryViewStyle.extendedList,
    LibraryViewStyle.grid2,
    LibraryViewStyle.grid3,
    LibraryViewStyle.adaptiveGrid,
    LibraryViewStyle.largeCovers,
  ];

  static LibraryViewStyle fromName(
    String? raw, [
    LibraryViewStyle fallback = LibraryViewStyle.classicList,
  ]) {
    return LibraryViewStyle.values.firstWhere(
      (e) => e.name == raw,
      orElse: () => fallback,
    );
  }
}

class SectionViewConfig {
  const SectionViewConfig({
    this.style = LibraryViewStyle.classicList,
    this.columns = 2,
    this.coverSize = 50,
    this.spacing = 12,
    this.coverRadius = 8,
    this.showTitle = true,
    this.showArtist = true,
    this.showDuration = true,
    this.showFavoriteBadge = true,
    this.compactDensity = false,
  });

  final LibraryViewStyle style;
  final int columns;
  final double coverSize;
  final double spacing;
  final double coverRadius;
  final bool showTitle;
  final bool showArtist;
  final bool showDuration;
  final bool showFavoriteBadge;
  final bool compactDensity;

  SectionViewConfig copyWith({
    LibraryViewStyle? style,
    int? columns,
    double? coverSize,
    double? spacing,
    double? coverRadius,
    bool? showTitle,
    bool? showArtist,
    bool? showDuration,
    bool? showFavoriteBadge,
    bool? compactDensity,
  }) {
    return SectionViewConfig(
      style: style ?? this.style,
      columns: columns ?? this.columns,
      coverSize: coverSize ?? this.coverSize,
      spacing: spacing ?? this.spacing,
      coverRadius: coverRadius ?? this.coverRadius,
      showTitle: showTitle ?? this.showTitle,
      showArtist: showArtist ?? this.showArtist,
      showDuration: showDuration ?? this.showDuration,
      showFavoriteBadge: showFavoriteBadge ?? this.showFavoriteBadge,
      compactDensity: compactDensity ?? this.compactDensity,
    );
  }

  Map<String, dynamic> toJson() => {
    'style': style.name,
    'columns': columns,
    'coverSize': coverSize,
    'spacing': spacing,
    'coverRadius': coverRadius,
    'showTitle': showTitle,
    'showArtist': showArtist,
    'showDuration': showDuration,
    'showFavoriteBadge': showFavoriteBadge,
    'compactDensity': compactDensity,
  };

  factory SectionViewConfig.fromJson(
    Map<String, dynamic>? map, {
    LibraryViewStyle defaultStyle = LibraryViewStyle.classicList,
  }) {
    if (map == null) return SectionViewConfig(style: defaultStyle);
    return SectionViewConfig(
      style: LibraryViewStyle.fromName(map['style'] as String?, defaultStyle),
      columns: ((map['columns'] as num?)?.toInt() ?? 2).clamp(2, 5),
      coverSize: ((map['coverSize'] as num?)?.toDouble() ?? 50).clamp(36, 96),
      spacing: ((map['spacing'] as num?)?.toDouble() ?? 12).clamp(4, 24),
      coverRadius: ((map['coverRadius'] as num?)?.toDouble() ?? 8).clamp(0, 28),
      showTitle: (map['showTitle'] as bool?) ?? true,
      showArtist: (map['showArtist'] as bool?) ?? true,
      showDuration: (map['showDuration'] as bool?) ?? true,
      showFavoriteBadge: (map['showFavoriteBadge'] as bool?) ?? true,
      compactDensity: (map['compactDensity'] as bool?) ?? false,
    );
  }
}

enum LibrarySectionKey {
  songs('Canciones'),
  artists('Artistas'),
  albums('Álbumes'),
  folders('Carpetas'),
  playlists('Playlists'),
  favorites('Favoritos');

  const LibrarySectionKey(this.label);
  final String label;
}

enum PlayerDesignStyle {
  classic('Clásico'),
  minimal('Moderno minimalista'),
  fullscreenCover('Portada pantalla completa'),
  vinyl('Disco de vinilo'),
  compactDisc('Disco compacto CD'),
  retroCassette('Casete retro'),
  amoled('Estilo AMOLED'),
  translucentGlass('Cristal translúcido'),
  floatingCover('Portada flotante'),
  albumCarousel('Carrusel de álbumes'),
  visualizer('Con visualizador musical'),
  lyricsFocused('Centrado en letras');

  const PlayerDesignStyle(this.label);
  final String label;

  static const List<PlayerDesignStyle> curatedStyles = [
    PlayerDesignStyle.minimal,
    PlayerDesignStyle.classic,
    PlayerDesignStyle.fullscreenCover,
    PlayerDesignStyle.amoled,
    PlayerDesignStyle.vinyl,
    PlayerDesignStyle.compactDisc,
    PlayerDesignStyle.floatingCover,
    PlayerDesignStyle.lyricsFocused,
  ];

  static PlayerDesignStyle fromName(String? raw) =>
      PlayerDesignStyle.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => PlayerDesignStyle.minimal,
      );
}

enum PlayerScrollNavigationMode {
  vertical('Desplazamiento vertical'),
  horizontal('Desplazamiento horizontal'),
  buttonsOnly('Clásica con botones'),
  disabled('Gestos desactivados');

  const PlayerScrollNavigationMode(this.label);
  final String label;

  static PlayerScrollNavigationMode fromName(String? raw) =>
      PlayerScrollNavigationMode.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => PlayerScrollNavigationMode.vertical,
      );
}

enum MiniPlayerStyle {
  floating('Flotante'),
  integrated('Integrado'),
  compact('Compacto'),
  transparent('Transparente'),
  minimal('Minimalista'),
  dynamicColor('Colores dinámicos'),
  capsule('Estilo cápsula');

  const MiniPlayerStyle(this.label);
  final String label;

  static const List<MiniPlayerStyle> curatedStyles = [
    MiniPlayerStyle.floating,
    MiniPlayerStyle.integrated,
    MiniPlayerStyle.compact,
    MiniPlayerStyle.minimal,
    MiniPlayerStyle.dynamicColor,
    MiniPlayerStyle.capsule,
  ];

  static MiniPlayerStyle fromName(String? raw) => MiniPlayerStyle.values
      .firstWhere((e) => e.name == raw, orElse: () => MiniPlayerStyle.floating);
}

enum ScrollEffectType {
  classic('Clásico', 'Desplazamiento natural y limpio.'),
  cascade('Cascada', 'Aparición progresiva con pequeños retrasos.'),
  fade('Fade', 'Entrada y salida suave por opacidad.'),
  scale('Scale', 'Ligero aumento al acercarse al centro.'),
  parallax('Paralaje', 'Portadas y fondos a velocidades distintas.'),
  stack('Stack', 'Tarjetas superpuestas como una pila.'),
  coverFlow('Cover Flow', 'Perspectiva 3D en portadas laterales.'),
  carousel3d('Carrusel 3D', 'Giro tridimensional suave al deslizar.'),
  zoom('Zoom', 'La nueva portada se acerca progresivamente.'),
  blur('Desenfoque', 'La portada saliente pierde nitidez.'),
  sideSlide('Deslizamiento lateral', 'Entrada limpia desde los costados.'),
  wave('Onda', 'Movimiento ondulado al desplazarse.'),
  depth('Profundidad', 'Simulación de planos y distancias.'),
  cube3d('Cubo 3D', 'Transición simulando rotación de un cubo.'),
  blinds('Persiana', 'Revelado progresivo de la portada.'),
  vinylDisc('Disco de vinilo', 'Transformación visual a disco giratorio.'),
  minimal('Minimalista', 'Transiciones discretas y rápidas.'),
  none('Sin animaciones', 'Máximo rendimiento y menor consumo.');

  const ScrollEffectType(this.label, this.description);
  final String label;
  final String description;

  static const List<ScrollEffectType> curatedLightEffects = [
    ScrollEffectType.classic,
    ScrollEffectType.minimal,
    ScrollEffectType.fade,
    ScrollEffectType.scale,
    ScrollEffectType.sideSlide,
    ScrollEffectType.none,
  ];

  static ScrollEffectType fromName(String? raw) => ScrollEffectType.values
      .firstWhere((e) => e.name == raw, orElse: () => ScrollEffectType.scale);
}

class MotionPreferences {
  const MotionPreferences({
    this.libraryEffect = ScrollEffectType.classic,
    this.homeEffect = ScrollEffectType.none,
    this.trackChangeEffect = ScrollEffectType.scale,
    this.playerOpenEffect = ScrollEffectType.fade,
    this.navigationEffect = ScrollEffectType.minimal,
    this.intensity = 0.65,
    this.speed = 1.0,
    this.durationMs = 240,
    this.reverseDirection = false,
    this.depth = 0.5,
    this.blurAmount = 0.0,
  });

  final ScrollEffectType libraryEffect;
  final ScrollEffectType homeEffect;
  final ScrollEffectType trackChangeEffect;
  final ScrollEffectType playerOpenEffect;
  final ScrollEffectType navigationEffect;
  final double intensity;
  final double speed;
  final int durationMs;
  final bool reverseDirection;
  final double depth;
  final double blurAmount;

  Duration get effectiveDuration => Duration(
    milliseconds: (durationMs / speed.clamp(0.4, 2.0)).round().clamp(80, 900),
  );

  MotionPreferences copyWith({
    ScrollEffectType? libraryEffect,
    ScrollEffectType? homeEffect,
    ScrollEffectType? trackChangeEffect,
    ScrollEffectType? playerOpenEffect,
    ScrollEffectType? navigationEffect,
    double? intensity,
    double? speed,
    int? durationMs,
    bool? reverseDirection,
    double? depth,
    double? blurAmount,
  }) {
    return MotionPreferences(
      libraryEffect: libraryEffect ?? this.libraryEffect,
      homeEffect: homeEffect ?? this.homeEffect,
      trackChangeEffect: trackChangeEffect ?? this.trackChangeEffect,
      playerOpenEffect: playerOpenEffect ?? this.playerOpenEffect,
      navigationEffect: navigationEffect ?? this.navigationEffect,
      intensity: intensity ?? this.intensity,
      speed: speed ?? this.speed,
      durationMs: durationMs ?? this.durationMs,
      reverseDirection: reverseDirection ?? this.reverseDirection,
      depth: depth ?? this.depth,
      blurAmount: blurAmount ?? this.blurAmount,
    );
  }

  Map<String, dynamic> toJson() => {
    'libraryEffect': libraryEffect.name,
    'homeEffect': homeEffect.name,
    'trackChangeEffect': trackChangeEffect.name,
    'playerOpenEffect': playerOpenEffect.name,
    'navigationEffect': navigationEffect.name,
    'intensity': intensity,
    'speed': speed,
    'durationMs': durationMs,
    'reverseDirection': reverseDirection,
    'depth': depth,
    'blurAmount': blurAmount,
  };

  factory MotionPreferences.fromJson(Map<String, dynamic>? map) {
    if (map == null) return const MotionPreferences();
    return MotionPreferences(
      libraryEffect: ScrollEffectType.fromName(map['libraryEffect'] as String?),
      homeEffect: ScrollEffectType.fromName(map['homeEffect'] as String?),
      trackChangeEffect: ScrollEffectType.fromName(
        map['trackChangeEffect'] as String?,
      ),
      playerOpenEffect: ScrollEffectType.fromName(
        map['playerOpenEffect'] as String?,
      ),
      navigationEffect: ScrollEffectType.fromName(
        map['navigationEffect'] as String?,
      ),
      intensity: ((map['intensity'] as num?)?.toDouble() ?? 0.65).clamp(
        0.0,
        1.0,
      ),
      speed: ((map['speed'] as num?)?.toDouble() ?? 1.0).clamp(0.5, 2.0),
      durationMs: ((map['durationMs'] as num?)?.toInt() ?? 240).clamp(100, 700),
      reverseDirection: (map['reverseDirection'] as bool?) ?? false,
      depth: ((map['depth'] as num?)?.toDouble() ?? 0.5).clamp(0.0, 1.0),
      blurAmount: ((map['blurAmount'] as num?)?.toDouble() ?? 0.0).clamp(
        0.0,
        18.0,
      ),
    );
  }
}

enum VisualizerStyle {
  frequencyBars('Barras de frecuencia'),
  waves('Ondas'),
  circularSpectrum('Espectro circular'),
  particles('Partículas'),
  dynamicLines('Líneas dinámicas'),
  coverPulse('Pulso alrededor de portada'),
  minimalSpectrum('Espectro minimalista'),
  neonWaves('Ondas de neón');

  const VisualizerStyle(this.label);
  final String label;

  static const List<VisualizerStyle> curatedLightStyles = [
    VisualizerStyle.frequencyBars,
    VisualizerStyle.minimalSpectrum,
    VisualizerStyle.waves,
    VisualizerStyle.circularSpectrum,
    VisualizerStyle.dynamicLines,
  ];

  static VisualizerStyle fromName(String? raw) =>
      VisualizerStyle.values.firstWhere(
        (e) => e.name == raw,
        orElse: () => VisualizerStyle.frequencyBars,
      );
}

class VisualizerPreferences {
  const VisualizerPreferences({
    this.enabled = false,
    this.style = VisualizerStyle.frequencyBars,
    this.customColor,
    this.intensity = 0.75,
    this.speed = 1.0,
    this.height = 68.0,
    this.opacity = 0.85,
    this.sensitivity = 0.75,
    this.behindCover = false,
  });

  final bool enabled;
  final VisualizerStyle style;
  final int? customColor;
  final double intensity;
  final double speed;
  final double height;
  final double opacity;
  final double sensitivity;
  final bool behindCover;

  VisualizerPreferences copyWith({
    bool? enabled,
    VisualizerStyle? style,
    int? customColor,
    bool clearCustomColor = false,
    double? intensity,
    double? speed,
    double? height,
    double? opacity,
    double? sensitivity,
    bool? behindCover,
  }) {
    return VisualizerPreferences(
      enabled: enabled ?? this.enabled,
      style: style ?? this.style,
      customColor: clearCustomColor ? null : (customColor ?? this.customColor),
      intensity: intensity ?? this.intensity,
      speed: speed ?? this.speed,
      height: height ?? this.height,
      opacity: opacity ?? this.opacity,
      sensitivity: sensitivity ?? this.sensitivity,
      behindCover: behindCover ?? this.behindCover,
    );
  }

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'style': style.name,
    'customColor': customColor,
    'intensity': intensity,
    'speed': speed,
    'height': height,
    'opacity': opacity,
    'sensitivity': sensitivity,
    'behindCover': behindCover,
  };

  factory VisualizerPreferences.fromJson(Map<String, dynamic>? map) {
    if (map == null) return const VisualizerPreferences();
    return VisualizerPreferences(
      enabled: (map['enabled'] as bool?) ?? false,
      style: VisualizerStyle.fromName(map['style'] as String?),
      customColor: (map['customColor'] as num?)?.toInt(),
      intensity: ((map['intensity'] as num?)?.toDouble() ?? 0.75).clamp(
        0.1,
        1.0,
      ),
      speed: ((map['speed'] as num?)?.toDouble() ?? 1.0).clamp(0.4, 2.0),
      height: ((map['height'] as num?)?.toDouble() ?? 68.0).clamp(36.0, 140.0),
      opacity: ((map['opacity'] as num?)?.toDouble() ?? 0.85).clamp(0.2, 1.0),
      sensitivity: ((map['sensitivity'] as num?)?.toDouble() ?? 0.75).clamp(
        0.2,
        1.0,
      ),
      behindCover: (map['behindCover'] as bool?) ?? false,
    );
  }
}

enum HomeSectionId {
  continueListening('Continuar escuchando'),
  quickShuffle('Mezcla aleatoria'),
  recentlyPlayed('Reproducidas recientemente'),
  favorites('Tus canciones favoritas'),
  recentlyAdded('Agregadas recientemente'),
  topArtists('Tus artistas más escuchados'),
  recentAlbums('Álbumes recientes'),
  playlists('Tus playlists'),
  mostPlayed('Canciones más reproducidas'),
  discoverLibrary('Descubre tu biblioteca'),
  forgottenTracks('Hace tiempo no escuchas'),
  localRecommendations('Recomendaciones locales');

  const HomeSectionId(this.label);
  final String label;

  static HomeSectionId? fromName(String? raw) {
    for (final item in HomeSectionId.values) {
      if (item.name == raw) return item;
    }
    return null;
  }
}

class LibraryScanFilters {
  const LibraryScanFilters({
    this.minDurationSeconds = 0,
    this.minFileSizeKb = 0,
    this.hideVoiceNotesAndRingtones = false,
  });

  final int minDurationSeconds;
  final int minFileSizeKb;
  final bool hideVoiceNotesAndRingtones;

  LibraryScanFilters copyWith({
    int? minDurationSeconds,
    int? minFileSizeKb,
    bool? hideVoiceNotesAndRingtones,
  }) {
    return LibraryScanFilters(
      minDurationSeconds: minDurationSeconds ?? this.minDurationSeconds,
      minFileSizeKb: minFileSizeKb ?? this.minFileSizeKb,
      hideVoiceNotesAndRingtones:
          hideVoiceNotesAndRingtones ?? this.hideVoiceNotesAndRingtones,
    );
  }

  Map<String, dynamic> toJson() => {
    'minDurationSeconds': minDurationSeconds,
    'minFileSizeKb': minFileSizeKb,
    'hideVoiceNotesAndRingtones': hideVoiceNotesAndRingtones,
  };

  factory LibraryScanFilters.fromJson(Map<String, dynamic>? map) {
    if (map == null) return const LibraryScanFilters();
    return LibraryScanFilters(
      minDurationSeconds: ((map['minDurationSeconds'] as num?)?.toInt() ?? 0)
          .clamp(0, 600),
      minFileSizeKb: ((map['minFileSizeKb'] as num?)?.toInt() ?? 0).clamp(
        0,
        50000,
      ),
      hideVoiceNotesAndRingtones:
          (map['hideVoiceNotesAndRingtones'] as bool?) ?? false,
    );
  }
}

class AppPersonalization {
  const AppPersonalization({
    this.themePreset = ThemePresetId.elegantDark,
    this.colorRoles = const CustomColorRoles(),
    this.recentColors = const [
      0xFFE0483E,
      0xFF2B8CEE,
      0xFF1DB981,
      0xFF9C6BFF,
      0xFFF37A3A,
    ],
    this.favoriteColors = const [0xFFE0483E, 0xFF2B8CEE, 0xFF1DB981],
    this.useDynamicCoverColors = true,
    this.playerBlurBackground = false,
    this.playerBlurSigma = 14.0,
    this.playerDesign = PlayerDesignStyle.minimal,
    this.playerScrollMode = PlayerScrollNavigationMode.vertical,
    this.tapCoverTogglesControls = true,
    this.miniPlayerStyle = MiniPlayerStyle.floating,
    this.sectionViews = const {},
    this.motion = const MotionPreferences(),
    this.visualizer = const VisualizerPreferences(),
    this.homeSectionOrder = HomeSectionId.values,
    this.hiddenHomeSections = const {},
    this.homeCompactCards = false,
    this.initialTabIndex = 0,
    this.showSongsTab = true,
    this.showArtistsTab = true,
    this.showAlbumsTab = true,
    this.showPlaylistsTab = true,
    this.showPlayerQueue = true,
    this.showPlayerLyrics = true,
    this.showPlayerEqualizer = true,
    this.showPlayerSleepTimer = true,
    this.showPlayerDrivingMode = true,
    this.showPlayerTouchLock = true,
    this.fontScale = 1.0,
    this.roundedIcons = true,
    this.performanceMode = false,
    this.batterySaverMode = false,
    this.language = AppLanguage.es,
    this.scanFilters = const LibraryScanFilters(),
    this.onboardingCompleted = true,
    this.swipeHintSeen = false,
    this.lyricsFontSize = 19.0,
  });

  final ThemePresetId themePreset;
  final CustomColorRoles colorRoles;
  final List<int> recentColors;
  final List<int> favoriteColors;
  final bool useDynamicCoverColors;
  final bool playerBlurBackground;
  final double playerBlurSigma;
  final PlayerDesignStyle playerDesign;
  final PlayerScrollNavigationMode playerScrollMode;
  final bool tapCoverTogglesControls;
  final MiniPlayerStyle miniPlayerStyle;
  final Map<LibrarySectionKey, SectionViewConfig> sectionViews;
  final MotionPreferences motion;
  final VisualizerPreferences visualizer;
  final List<HomeSectionId> homeSectionOrder;
  final Set<HomeSectionId> hiddenHomeSections;
  final bool homeCompactCards;
  final int initialTabIndex;
  final bool showSongsTab;
  final bool showArtistsTab;
  final bool showAlbumsTab;
  final bool showPlaylistsTab;
  final bool showPlayerQueue;
  final bool showPlayerLyrics;
  final bool showPlayerEqualizer;
  final bool showPlayerSleepTimer;
  final bool showPlayerDrivingMode;
  final bool showPlayerTouchLock;
  final double fontScale;
  final bool roundedIcons;
  final bool performanceMode;
  final bool batterySaverMode;
  final AppLanguage language;
  final LibraryScanFilters scanFilters;
  final bool onboardingCompleted;
  final bool swipeHintSeen;
  final double lyricsFontSize;

  bool get reduceHeavyEffects =>
      performanceMode ||
      batterySaverMode ||
      motion.libraryEffect == ScrollEffectType.none;

  SectionViewConfig viewForSection(LibrarySectionKey key) {
    final existing = sectionViews[key];
    if (existing != null) return existing;
    if (key == LibrarySectionKey.albums) {
      return const SectionViewConfig(
        style: LibraryViewStyle.adaptiveGrid,
        columns: 2,
        coverRadius: 10,
      );
    }
    return const SectionViewConfig(style: LibraryViewStyle.classicList);
  }

  AppPersonalization copyWith({
    ThemePresetId? themePreset,
    CustomColorRoles? colorRoles,
    List<int>? recentColors,
    List<int>? favoriteColors,
    bool? useDynamicCoverColors,
    bool? playerBlurBackground,
    double? playerBlurSigma,
    PlayerDesignStyle? playerDesign,
    PlayerScrollNavigationMode? playerScrollMode,
    bool? tapCoverTogglesControls,
    MiniPlayerStyle? miniPlayerStyle,
    Map<LibrarySectionKey, SectionViewConfig>? sectionViews,
    MotionPreferences? motion,
    VisualizerPreferences? visualizer,
    List<HomeSectionId>? homeSectionOrder,
    Set<HomeSectionId>? hiddenHomeSections,
    bool? homeCompactCards,
    int? initialTabIndex,
    bool? showSongsTab,
    bool? showArtistsTab,
    bool? showAlbumsTab,
    bool? showPlaylistsTab,
    bool? showPlayerQueue,
    bool? showPlayerLyrics,
    bool? showPlayerEqualizer,
    bool? showPlayerSleepTimer,
    bool? showPlayerDrivingMode,
    bool? showPlayerTouchLock,
    double? fontScale,
    bool? roundedIcons,
    bool? performanceMode,
    bool? batterySaverMode,
    AppLanguage? language,
    LibraryScanFilters? scanFilters,
    bool? onboardingCompleted,
    bool? swipeHintSeen,
    double? lyricsFontSize,
  }) {
    return AppPersonalization(
      themePreset: themePreset ?? this.themePreset,
      colorRoles: colorRoles ?? this.colorRoles,
      recentColors: recentColors ?? this.recentColors,
      favoriteColors: favoriteColors ?? this.favoriteColors,
      useDynamicCoverColors:
          useDynamicCoverColors ?? this.useDynamicCoverColors,
      playerBlurBackground: playerBlurBackground ?? this.playerBlurBackground,
      playerBlurSigma: playerBlurSigma ?? this.playerBlurSigma,
      playerDesign: playerDesign ?? this.playerDesign,
      playerScrollMode: playerScrollMode ?? this.playerScrollMode,
      tapCoverTogglesControls:
          tapCoverTogglesControls ?? this.tapCoverTogglesControls,
      miniPlayerStyle: miniPlayerStyle ?? this.miniPlayerStyle,
      sectionViews: sectionViews ?? this.sectionViews,
      motion: motion ?? this.motion,
      visualizer: visualizer ?? this.visualizer,
      homeSectionOrder: homeSectionOrder ?? this.homeSectionOrder,
      hiddenHomeSections: hiddenHomeSections ?? this.hiddenHomeSections,
      homeCompactCards: homeCompactCards ?? this.homeCompactCards,
      initialTabIndex: initialTabIndex ?? this.initialTabIndex,
      showSongsTab: showSongsTab ?? this.showSongsTab,
      showArtistsTab: showArtistsTab ?? this.showArtistsTab,
      showAlbumsTab: showAlbumsTab ?? this.showAlbumsTab,
      showPlaylistsTab: showPlaylistsTab ?? this.showPlaylistsTab,
      showPlayerQueue: showPlayerQueue ?? this.showPlayerQueue,
      showPlayerLyrics: showPlayerLyrics ?? this.showPlayerLyrics,
      showPlayerEqualizer: showPlayerEqualizer ?? this.showPlayerEqualizer,
      showPlayerSleepTimer: showPlayerSleepTimer ?? this.showPlayerSleepTimer,
      showPlayerDrivingMode:
          showPlayerDrivingMode ?? this.showPlayerDrivingMode,
      showPlayerTouchLock: showPlayerTouchLock ?? this.showPlayerTouchLock,
      fontScale: fontScale ?? this.fontScale,
      roundedIcons: roundedIcons ?? this.roundedIcons,
      performanceMode: performanceMode ?? this.performanceMode,
      batterySaverMode: batterySaverMode ?? this.batterySaverMode,
      language: language ?? this.language,
      scanFilters: scanFilters ?? this.scanFilters,
      onboardingCompleted: onboardingCompleted ?? this.onboardingCompleted,
      swipeHintSeen: swipeHintSeen ?? this.swipeHintSeen,
      lyricsFontSize: lyricsFontSize ?? this.lyricsFontSize,
    );
  }

  Map<String, dynamic> toJson() => {
    'version': 1,
    'themePreset': themePreset.name,
    'colorRoles': colorRoles.toJson(),
    'recentColors': recentColors,
    'favoriteColors': favoriteColors,
    'useDynamicCoverColors': useDynamicCoverColors,
    'playerBlurBackground': playerBlurBackground,
    'playerBlurSigma': playerBlurSigma,
    'playerDesign': playerDesign.name,
    'playerScrollMode': playerScrollMode.name,
    'tapCoverTogglesControls': tapCoverTogglesControls,
    'miniPlayerStyle': miniPlayerStyle.name,
    'sectionViews': {
      for (final e in sectionViews.entries) e.key.name: e.value.toJson(),
    },
    'motion': motion.toJson(),
    'visualizer': visualizer.toJson(),
    'homeSectionOrder': homeSectionOrder.map((e) => e.name).toList(),
    'hiddenHomeSections': hiddenHomeSections.map((e) => e.name).toList(),
    'homeCompactCards': homeCompactCards,
    'initialTabIndex': initialTabIndex,
    'showSongsTab': showSongsTab,
    'showArtistsTab': showArtistsTab,
    'showAlbumsTab': showAlbumsTab,
    'showPlaylistsTab': showPlaylistsTab,
    'showPlayerQueue': showPlayerQueue,
    'showPlayerLyrics': showPlayerLyrics,
    'showPlayerEqualizer': showPlayerEqualizer,
    'showPlayerSleepTimer': showPlayerSleepTimer,
    'showPlayerDrivingMode': showPlayerDrivingMode,
    'showPlayerTouchLock': showPlayerTouchLock,
    'fontScale': fontScale,
    'roundedIcons': roundedIcons,
    'performanceMode': performanceMode,
    'batterySaverMode': batterySaverMode,
    'language': language.name,
    'scanFilters': scanFilters.toJson(),
    'onboardingCompleted': onboardingCompleted,
    'swipeHintSeen': swipeHintSeen,
    'lyricsFontSize': lyricsFontSize,
  };

  String toJsonString() => const JsonEncoder.withIndent('  ').convert(toJson());

  String exportThemeJson(String name) {
    return const JsonEncoder.withIndent('  ').convert({
      'type': 'reddy_music_theme',
      'version': 1,
      'name': name,
      'themePreset': themePreset.name,
      'useDynamicCoverColors': useDynamicCoverColors,
      'playerBlurBackground': playerBlurBackground,
      'playerBlurSigma': playerBlurSigma,
      'colorRoles': colorRoles.toJson(),
    });
  }

  static AppPersonalization fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return const AppPersonalization();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return const AppPersonalization();
      return AppPersonalization.fromJson(decoded);
    } catch (_) {
      return const AppPersonalization();
    }
  }

  factory AppPersonalization.fromJson(Map<String, dynamic> map) {
    final rawSectionViews = map['sectionViews'] as Map<String, dynamic>?;
    final parsedSectionViews = <LibrarySectionKey, SectionViewConfig>{};
    if (rawSectionViews != null) {
      for (final key in LibrarySectionKey.values) {
        final v = rawSectionViews[key.name];
        if (v is Map<String, dynamic>) {
          parsedSectionViews[key] = SectionViewConfig.fromJson(v);
        }
      }
    }

    final rawOrder = (map['homeSectionOrder'] as List<dynamic>?)
        ?.cast<String>()
        .map(HomeSectionId.fromName)
        .nonNulls
        .toList();
    final mergedOrder = <HomeSectionId>[
      ...?rawOrder,
      for (final s in HomeSectionId.values)
        if (rawOrder == null || !rawOrder.contains(s)) s,
    ];

    final hiddenSet =
        (map['hiddenHomeSections'] as List<dynamic>?)
            ?.cast<String>()
            .map(HomeSectionId.fromName)
            .nonNulls
            .toSet() ??
        const <HomeSectionId>{};

    return AppPersonalization(
      themePreset: ThemePresetId.fromName(map['themePreset'] as String?),
      colorRoles: CustomColorRoles.fromJson(
        map['colorRoles'] as Map<String, dynamic>?,
      ),
      recentColors:
          (map['recentColors'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [0xFFE0483E, 0xFF2B8CEE, 0xFF1DB981, 0xFF9C6BFF, 0xFFF37A3A],
      favoriteColors:
          (map['favoriteColors'] as List<dynamic>?)
              ?.map((e) => (e as num).toInt())
              .toList() ??
          const [0xFFE0483E, 0xFF2B8CEE, 0xFF1DB981],
      useDynamicCoverColors: (map['useDynamicCoverColors'] as bool?) ?? true,
      playerBlurBackground: (map['playerBlurBackground'] as bool?) ?? true,
      playerBlurSigma: ((map['playerBlurSigma'] as num?)?.toDouble() ?? 24.0)
          .clamp(0, 40),
      playerDesign: PlayerDesignStyle.fromName(map['playerDesign'] as String?),
      playerScrollMode: PlayerScrollNavigationMode.fromName(
        map['playerScrollMode'] as String?,
      ),
      tapCoverTogglesControls:
          (map['tapCoverTogglesControls'] as bool?) ?? true,
      miniPlayerStyle: MiniPlayerStyle.fromName(
        map['miniPlayerStyle'] as String?,
      ),
      sectionViews: parsedSectionViews,
      motion: MotionPreferences.fromJson(
        map['motion'] as Map<String, dynamic>?,
      ),
      visualizer: VisualizerPreferences.fromJson(
        map['visualizer'] as Map<String, dynamic>?,
      ),
      homeSectionOrder: mergedOrder,
      hiddenHomeSections: hiddenSet,
      homeCompactCards: (map['homeCompactCards'] as bool?) ?? false,
      initialTabIndex: ((map['initialTabIndex'] as num?)?.toInt() ?? 0).clamp(
        0,
        4,
      ),
      showSongsTab: map['showSongsTab'] as bool? ?? true,
      showArtistsTab: map['showArtistsTab'] as bool? ?? true,
      showAlbumsTab: map['showAlbumsTab'] as bool? ?? true,
      showPlaylistsTab: map['showPlaylistsTab'] as bool? ?? true,
      showPlayerQueue: map['showPlayerQueue'] as bool? ?? true,
      showPlayerLyrics: map['showPlayerLyrics'] as bool? ?? true,
      showPlayerEqualizer: map['showPlayerEqualizer'] as bool? ?? true,
      showPlayerSleepTimer: map['showPlayerSleepTimer'] as bool? ?? true,
      showPlayerDrivingMode: map['showPlayerDrivingMode'] as bool? ?? true,
      showPlayerTouchLock: map['showPlayerTouchLock'] as bool? ?? true,
      fontScale: ((map['fontScale'] as num?)?.toDouble() ?? 1.0).clamp(
        0.85,
        1.3,
      ),
      roundedIcons: (map['roundedIcons'] as bool?) ?? true,
      performanceMode: (map['performanceMode'] as bool?) ?? false,
      batterySaverMode: (map['batterySaverMode'] as bool?) ?? false,
      language: AppLanguage.fromCode(map['language'] as String?),
      scanFilters: LibraryScanFilters.fromJson(
        map['scanFilters'] as Map<String, dynamic>?,
      ),
      onboardingCompleted: (map['onboardingCompleted'] as bool?) ?? true,
      swipeHintSeen: (map['swipeHintSeen'] as bool?) ?? false,
      lyricsFontSize: ((map['lyricsFontSize'] as num?)?.toDouble() ?? 19.0)
          .clamp(13, 30),
    );
  }
}
