import 'app_translations_en.dart';

enum AppLanguage {
  es('Español'),
  en('English');

  const AppLanguage(this.label);
  final String label;

  static AppLanguage fromCode(String? code) =>
      code == 'en' ? AppLanguage.en : AppLanguage.es;
}

class NavTranslations {
  const NavTranslations({
    required this.home,
    required this.search,
    required this.library,
    required this.favorites,
    required this.playlists,
    required this.stats,
    required this.personalization,
    required this.premium,
    required this.settings,
  });

  final String home;
  final String search;
  final String library;
  final String favorites;
  final String playlists;
  final String stats;
  final String personalization;
  final String premium;
  final String settings;
}

class CommonTranslations {
  const CommonTranslations({
    required this.playAll,
    required this.shuffle,
    required this.playNow,
    required this.playNext,
    required this.addToQueue,
    required this.addToPlaylist,
    required this.addToFavorites,
    required this.removeFromFavorites,
    required this.trackInfo,
    required this.shareSong,
    required this.shareInfo,
    required this.shuffleAll,
    required this.save,
    required this.cancel,
    required this.restoreDefaults,
    required this.change,
    required this.choose,
  });

  final String playAll;
  final String shuffle;
  final String playNow;
  final String playNext;
  final String addToQueue;
  final String addToPlaylist;
  final String addToFavorites;
  final String removeFromFavorites;
  final String trackInfo;
  final String shareSong;
  final String shareInfo;
  final String shuffleAll;
  final String save;
  final String cancel;
  final String restoreDefaults;
  final String change;
  final String choose;
}

class SearchTranslations {
  const SearchTranslations({
    required this.placeholder,
    required this.emptyTitle,
    required this.emptySubtitle,
    required this.recentSearches,
    required this.clearHistory,
    required this.exploreCategories,
  });

  final String placeholder;
  final String emptyTitle;
  final String emptySubtitle;
  final String recentSearches;
  final String clearHistory;
  final String exploreCategories;
}

class PlayerTranslations {
  const PlayerTranslations({
    required this.queueTitle,
    required this.lyricsTitle,
    required this.equalizerTitle,
    required this.sleepTimerTitle,
    required this.drivingModeTitle,
    required this.touchLockTitle,
    required this.swipeHintText,
    required this.premiumFreeTag,
  });

  final String queueTitle;
  final String lyricsTitle;
  final String equalizerTitle;
  final String sleepTimerTitle;
  final String drivingModeTitle;
  final String touchLockTitle;
  final String swipeHintText;
  final String premiumFreeTag;
}

class ProfileTranslations {
  const ProfileTranslations({
    required this.title,
    required this.defaultUser,
    required this.localProfileSubtitle,
    required this.yourName,
    required this.nameLabel,
    required this.nameHint,
    required this.nameSaved,
    required this.avatarTitle,
    required this.avatarSubtitle,
    required this.avatarUpdated,
    required this.avatarRemoved,
    required this.avatarTooltip,
    required this.removeAvatarTooltip,
    required this.bannerTitle,
    required this.bannerSubtitle,
    required this.bannerUpdated,
    required this.bannerRemoved,
    required this.bannerTooltip,
    required this.removeBannerTooltip,
    required this.storageNote,
    required this.settingsCardSubtitleSet,
    required this.settingsCardSubtitleEmpty,
  });

  final String title;
  final String defaultUser;
  final String localProfileSubtitle;
  final String yourName;
  final String nameLabel;
  final String nameHint;
  final String nameSaved;
  final String avatarTitle;
  final String avatarSubtitle;
  final String avatarUpdated;
  final String avatarRemoved;
  final String avatarTooltip;
  final String removeAvatarTooltip;
  final String bannerTitle;
  final String bannerSubtitle;
  final String bannerUpdated;
  final String bannerRemoved;
  final String bannerTooltip;
  final String removeBannerTooltip;
  final String storageNote;
  final String settingsCardSubtitleSet;
  final String settingsCardSubtitleEmpty;
}

class SettingsTranslations {
  const SettingsTranslations({
    required this.personalizationSection,
    required this.audioAdvancedTitle,
    required this.audioAdvancedSubtitle,
    required this.pulseSubtitle,
    required this.librarySection,
    required this.languageAndPerformanceSection,
    required this.appLanguageTitle,
    required this.performanceModeTitle,
    required this.performanceModeSubtitle,
    required this.batterySaverTitle,
    required this.batterySaverSubtitle,
    required this.backupSection,
  });

  final String personalizationSection;
  final String audioAdvancedTitle;
  final String audioAdvancedSubtitle;
  final String pulseSubtitle;
  final String librarySection;
  final String languageAndPerformanceSection;
  final String appLanguageTitle;
  final String performanceModeTitle;
  final String performanceModeSubtitle;
  final String batterySaverTitle;
  final String batterySaverSubtitle;
  final String backupSection;
}

class MaintenanceTranslations {
  const MaintenanceTranslations({
    required this.title,
    required this.settingsSubtitle,
    required this.refreshTooltip,
    required this.duplicatesLabel,
    required this.noCoverLabel,
    required this.freeCacheLabel,
    required this.orphanCacheTitle,
    required this.orphanCacheEmpty,
    required this.cleaningLabel,
    required this.freeSpaceAction,
    required this.noCoverSectionTitle,
    required this.noCoverEmpty,
    required this.coverButton,
    required this.duplicatesSectionTitle,
    required this.duplicatesEmpty,
    required this.identicalBadge,
    required this.similarBadge,
    required this.noPath,
    required this.infoTooltip,
  });

  final String title;
  final String settingsSubtitle;
  final String refreshTooltip;
  final String duplicatesLabel;
  final String noCoverLabel;
  final String freeCacheLabel;
  final String orphanCacheTitle;
  final String orphanCacheEmpty;
  final String cleaningLabel;
  final String freeSpaceAction;
  final String noCoverSectionTitle;
  final String noCoverEmpty;
  final String coverButton;
  final String duplicatesSectionTitle;
  final String duplicatesEmpty;
  final String identicalBadge;
  final String similarBadge;
  final String noPath;
  final String infoTooltip;
}

class AppTranslationBundle {
  const AppTranslationBundle({
    required this.nav,
    required this.common,
    required this.search,
    required this.player,
    required this.profile,
    required this.settings,
    required this.maintenance,
    required this.morningGreeting,
    required this.afternoonGreeting,
    required this.eveningGreeting,
  });

  final NavTranslations nav;
  final CommonTranslations common;
  final SearchTranslations search;
  final PlayerTranslations player;
  final ProfileTranslations profile;
  final SettingsTranslations settings;
  final MaintenanceTranslations maintenance;
  final String morningGreeting;
  final String afternoonGreeting;
  final String eveningGreeting;
}

const AppTranslationBundle _esBundle = AppTranslationBundle(
  nav: NavTranslations(
    home: 'Inicio',
    search: 'Buscar',
    library: 'Biblioteca',
    favorites: 'Favoritos',
    playlists: 'Playlists',
    stats: 'Reddy Pulse',
    personalization: 'Personalización',
    premium: 'Premium',
    settings: 'Ajustes',
  ),
  common: CommonTranslations(
    playAll: 'Reproducir',
    shuffle: 'Aleatorio',
    playNow: 'Reproducir',
    playNext: 'Reproducir a continuación',
    addToQueue: 'Agregar a la cola',
    addToPlaylist: 'Agregar a playlist',
    addToFavorites: 'Agregar a favoritos',
    removeFromFavorites: 'Quitar de favoritos',
    trackInfo: 'Información',
    shareSong: 'Compartir canción',
    shareInfo: 'Compartir información',
    shuffleAll: 'Mezcla aleatoria',
    save: 'Guardar',
    cancel: 'Cancelar',
    restoreDefaults: 'Restaurar predeterminados',
    change: 'Cambiar',
    choose: 'Elegir',
  ),
  search: SearchTranslations(
    placeholder: 'Buscar canciones, artistas, álbumes o carpetas',
    emptyTitle: 'No encontramos esa canción.',
    emptySubtitle: 'Intenta buscar por el nombre del artista o álbum.',
    recentSearches: 'Búsquedas recientes',
    clearHistory: 'Borrar todo',
    exploreCategories: 'Explora tu música',
  ),
  player: PlayerTranslations(
    queueTitle: 'Cola de reproducción',
    lyricsTitle: 'Letras',
    equalizerTitle: 'Audio y Ecualizador',
    sleepTimerTitle: 'Temporizador de apagado',
    drivingModeTitle: 'Modo conducción',
    touchLockTitle: 'Bloqueo táctil',
    swipeHintText: 'Desliza arriba o abajo para cambiar de canción',
    premiumFreeTag: 'Premium · Gratis por ahora',
  ),
  profile: ProfileTranslations(
    title: 'Mi perfil',
    defaultUser: 'Usuario',
    localProfileSubtitle: 'Perfil local en este dispositivo',
    yourName: 'Tu nombre',
    nameLabel: 'Nombre',
    nameHint: 'Ej. Roberto',
    nameSaved: 'Nombre guardado.',
    avatarTitle: 'Foto de perfil',
    avatarSubtitle: 'Recorte automático 1:1 · 320×320 px',
    avatarUpdated: 'Foto de perfil actualizada.',
    avatarRemoved: 'Foto de perfil eliminada.',
    avatarTooltip: 'Cambiar foto de perfil',
    removeAvatarTooltip: 'Quitar foto de perfil',
    bannerTitle: 'Banner de perfil',
    bannerSubtitle: 'Recorte automático 8:3 · 960×360 px',
    bannerUpdated: 'Banner actualizado.',
    bannerRemoved: 'Banner eliminado.',
    bannerTooltip: 'Cambiar banner',
    removeBannerTooltip: 'Quitar banner',
    storageNote: 'Tus imágenes se optimizan localmente (menos de 300 KB en total) y al cambiarlas se borra el archivo anterior automáticamente.',
    settingsCardSubtitleSet: 'Foto de perfil, banner y nombre',
    settingsCardSubtitleEmpty: 'Agrega tu nombre, foto y banner',
  ),
  settings: SettingsTranslations(
    personalizationSection: 'Personalización y experiencia',
    audioAdvancedTitle: 'Audio avanzado y ecualizador',
    audioAdvancedSubtitle:
        'Ecualizador, crossfade, velocidad, tono, A–B y temporizador',
    pulseSubtitle: 'Tu pulso musical: tiempo escuchado, Top 10, rachas y tarjeta compartible',
    librarySection: 'Biblioteca y Carpetas',
    languageAndPerformanceSection: 'Idioma y rendimiento',
    appLanguageTitle: 'Idioma de la aplicación',
    performanceModeTitle: 'Modo de rendimiento',
    performanceModeSubtitle:
        'Desactiva desenfoques, sombras, efectos 3D y visualizadores',
    batterySaverTitle: 'Modo ahorro de batería',
    batterySaverSubtitle: 'Minimiza animaciones continuas para reducir consumo',
    backupSection: 'Backup y Preferencias',
  ),
  maintenance: MaintenanceTranslations(
    title: 'Limpieza y mantenimiento',
    settingsSubtitle: 'Detecta duplicadas, pistas sin portada y libera caché',
    refreshTooltip: 'Volver a analizar',
    duplicatesLabel: 'Duplicadas',
    noCoverLabel: 'Sin portada',
    freeCacheLabel: 'Caché libre',
    orphanCacheTitle: 'Caché de portadas huérfanas',
    orphanCacheEmpty:
        'Tu caché de portadas está limpia. No hay imágenes sin uso.',
    cleaningLabel: 'Limpiando...',
    freeSpaceAction: 'Liberar',
    noCoverSectionTitle: 'Canciones sin portada',
    noCoverEmpty: 'Todas las canciones activas tienen carátula asignada.',
    coverButton: 'Portada',
    duplicatesSectionTitle: 'Posibles duplicadas',
    duplicatesEmpty: 'No se detectaron canciones duplicadas en tu biblioteca.',
    identicalBadge: 'Idénticas',
    similarBadge: 'Similar',
    noPath: 'Sin ruta',
    infoTooltip: 'Ver información o eliminar',
  ),
  morningGreeting: 'Buenos días',
  afternoonGreeting: 'Buenas tardes',
  eveningGreeting: 'Buenas noches',
);

const AppTranslationBundle _enBundle = AppTranslationBundle(
  nav: NavTranslations(
    home: 'Home',
    search: 'Search',
    library: 'Library',
    favorites: 'Favorites',
    playlists: 'Playlists',
    stats: 'Reddy Pulse',
    personalization: 'Personalization',
    premium: 'Premium',
    settings: 'Settings',
  ),
  common: CommonTranslations(
    playAll: 'Play all',
    shuffle: 'Shuffle',
    playNow: 'Play now',
    playNext: 'Play next',
    addToQueue: 'Add to queue',
    addToPlaylist: 'Add to playlist',
    addToFavorites: 'Add to favorites',
    removeFromFavorites: 'Remove from favorites',
    trackInfo: 'Track details',
    shareSong: 'Share song',
    shareInfo: 'Share details',
    shuffleAll: 'Shuffle mix',
    save: 'Save',
    cancel: 'Cancel',
    restoreDefaults: 'Restore defaults',
    change: 'Change',
    choose: 'Choose',
  ),
  search: SearchTranslations(
    placeholder: 'Search songs, artists, albums or folders',
    emptyTitle: "We couldn't find that song.",
    emptySubtitle: 'Try searching by artist name, album or folder.',
    recentSearches: 'Recent searches',
    clearHistory: 'Clear all',
    exploreCategories: 'Explore your music',
  ),
  player: PlayerTranslations(
    queueTitle: 'Playback queue',
    lyricsTitle: 'Lyrics',
    equalizerTitle: 'Audio & Equalizer',
    sleepTimerTitle: 'Sleep timer',
    drivingModeTitle: 'Driving mode',
    touchLockTitle: 'Touch lock',
    swipeHintText: 'Swipe up or down to switch tracks',
    premiumFreeTag: 'Premium · Free for now',
  ),
  profile: ProfileTranslations(
    title: 'My profile',
    defaultUser: 'User',
    localProfileSubtitle: 'Local profile on this device',
    yourName: 'Your name',
    nameLabel: 'Name',
    nameHint: 'e.g. Roberto',
    nameSaved: 'Name saved.',
    avatarTitle: 'Profile photo',
    avatarSubtitle: 'Auto square crop 1:1 · 320×320 px',
    avatarUpdated: 'Profile photo updated.',
    avatarRemoved: 'Profile photo removed.',
    avatarTooltip: 'Change profile photo',
    removeAvatarTooltip: 'Remove profile photo',
    bannerTitle: 'Profile banner',
    bannerSubtitle: 'Auto crop 8:3 · 960×360 px',
    bannerUpdated: 'Banner updated.',
    bannerRemoved: 'Banner removed.',
    bannerTooltip: 'Change banner',
    removeBannerTooltip: 'Remove banner',
    storageNote: 'Your images are optimized locally (under 300 KB total) and previous files are automatically removed when replaced.',
    settingsCardSubtitleSet: 'Profile photo, banner and name',
    settingsCardSubtitleEmpty: 'Add your name, photo and banner',
  ),
  settings: SettingsTranslations(
    personalizationSection: 'Personalization & experience',
    audioAdvancedTitle: 'Advanced audio & equalizer',
    audioAdvancedSubtitle:
        'Equalizer, crossfade, speed, pitch, A–B loop and sleep timer',
    pulseSubtitle:
        'Your music pulse: listening time, Top 10, streaks and shareable card',
    librarySection: 'Library & Folders',
    languageAndPerformanceSection: 'Language & performance',
    appLanguageTitle: 'App language',
    performanceModeTitle: 'Performance mode',
    performanceModeSubtitle:
        'Disables blurs, shadows, heavy effects and visualizers',
    batterySaverTitle: 'Battery saver mode',
    batterySaverSubtitle:
        'Minimizes continuous animations to reduce battery drain',
    backupSection: 'Backup & Preferences',
  ),
  maintenance: MaintenanceTranslations(
    title: 'Cleanup & maintenance',
    settingsSubtitle: 'Find duplicates, missing covers and clear unused cache',
    refreshTooltip: 'Scan again',
    duplicatesLabel: 'Duplicates',
    noCoverLabel: 'No cover',
    freeCacheLabel: 'Freeable cache',
    orphanCacheTitle: 'Orphan cover cache',
    orphanCacheEmpty: 'Your cover cache is clean. No unused images found.',
    cleaningLabel: 'Cleaning...',
    freeSpaceAction: 'Free',
    noCoverSectionTitle: 'Tracks without cover',
    noCoverEmpty: 'All active tracks have cover art assigned.',
    coverButton: 'Cover',
    duplicatesSectionTitle: 'Possible duplicates',
    duplicatesEmpty: 'No duplicate tracks detected in your library.',
    identicalBadge: 'Identical',
    similarBadge: 'Similar',
    noPath: 'No path',
    infoTooltip: 'View details or delete',
  ),
  morningGreeting: 'Good morning',
  afternoonGreeting: 'Good afternoon',
  eveningGreeting: 'Good evening',
);

const Map<AppLanguage, AppTranslationBundle> appTranslations = {
  AppLanguage.es: _esBundle,
  AppLanguage.en: _enBundle,
};

class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;
  bool get isEn => language == AppLanguage.en;
  AppTranslationBundle get bundle => appTranslations[language] ?? _esBundle;

  NavTranslations get nav => bundle.nav;
  CommonTranslations get common => bundle.common;
  SearchTranslations get search => bundle.search;
  PlayerTranslations get player => bundle.player;
  ProfileTranslations get profile => bundle.profile;
  SettingsTranslations get settingsSection => bundle.settings;
  MaintenanceTranslations get maintenance => bundle.maintenance;

  String get navHome => nav.home;
  String get navSearch => nav.search;
  String get navLibrary => nav.library;
  String get navFavorites => nav.favorites;
  String get navPlaylists => nav.playlists;
  String get navStats => nav.stats;
  String get navPersonalization => nav.personalization;
  String get navPremium => nav.premium;
  String get navSettings => nav.settings;

  String get playlists => nav.playlists;
  String get stats => nav.stats;
  String get personalization => nav.personalization;
  String get premium => nav.premium;
  String get settings => nav.settings;
  String get searchHint => search.placeholder;
  String get premiumFreeBadge => player.premiumFreeTag;
  String get playAll => common.playAll;
  String get shuffle => common.shuffle;

  String greetingForHour(int hour, {String? name}) {
    final base = hour >= 5 && hour < 12
        ? bundle.morningGreeting
        : (hour >= 12 && hour < 20
              ? bundle.afternoonGreeting
              : bundle.eveningGreeting);
    final clean = name?.trim() ?? '';
    return clean.isEmpty ? base : '$base, $clean';
  }

  String get searchPlaceholder => search.placeholder;
  String get searchEmptyTitle => search.emptyTitle;
  String get searchEmptySubtitle => search.emptySubtitle;
  String get recentSearches => search.recentSearches;
  String get clearHistory => search.clearHistory;
  String get exploreCategories => search.exploreCategories;

  String get playNow => common.playNow;
  String get playNext => common.playNext;
  String get addToQueue => common.addToQueue;
  String get addToPlaylist => common.addToPlaylist;
  String get addToFavorites => common.addToFavorites;
  String get removeFromFavorites => common.removeFromFavorites;
  String get trackInfo => common.trackInfo;
  String get shareSong => common.shareSong;
  String get shareInfo => common.shareInfo;
  String get shuffleAll => common.shuffleAll;
  String get save => common.save;
  String get cancel => common.cancel;
  String get restoreDefaults => common.restoreDefaults;

  String get premiumFreeTag => player.premiumFreeTag;

  bool get isEnglish => language == AppLanguage.en;

  String tr(String es, String en) => isEnglish ? en : es;

  String translate(String esText) =>
      isEnglish ? (kEnglishTranslations[esText] ?? esText) : esText;

  String get queueTitle => player.queueTitle;
  String get lyricsTitle => player.lyricsTitle;
  String get equalizerTitle => player.equalizerTitle;
  String get sleepTimerTitle => player.sleepTimerTitle;
  String get drivingModeTitle => player.drivingModeTitle;
  String get touchLockTitle => player.touchLockTitle;
  String get swipeHintText => player.swipeHintText;
}
