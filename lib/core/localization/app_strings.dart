/// Idiomas soportados por el sistema de traducciones centralizado de Reddy Music.
enum AppLanguage {
  es('Español'),
  en('English');

  const AppLanguage(this.label);
  final String label;

  static AppLanguage fromCode(String? code) =>
      code == 'en' ? AppLanguage.en : AppLanguage.es;
}

/// Diccionario centralizado de textos de la interfaz (Español predeterminado + Inglés).
class AppStrings {
  const AppStrings(this.language);

  final AppLanguage language;
  bool get isEn => language == AppLanguage.en;

  // Navegación principal
  String get navHome => isEn ? 'Home' : 'Inicio';
  String get navSearch => isEn ? 'Search' : 'Buscar';
  String get navLibrary => isEn ? 'Library' : 'Biblioteca';
  String get navFavorites => isEn ? 'Favorites' : 'Favoritos';
  String get navPlaylists => isEn ? 'Playlists' : 'Playlists';
  String get navStats => isEn ? 'Statistics' : 'Estadísticas';
  String get navPersonalization => isEn ? 'Personalization' : 'Personalización';
  String get navPremium => isEn ? 'Premium' : 'Premium';
  String get navSettings => isEn ? 'Settings' : 'Ajustes';

  // Alias breves convenientes
  String get playlists => navPlaylists;
  String get stats => navStats;
  String get personalization => navPersonalization;
  String get premium => navPremium;
  String get settings => navSettings;
  String get searchHint => searchPlaceholder;
  String get premiumFreeBadge => premiumFreeTag;
  String get playAll => isEn ? 'Play all' : 'Reproducir';
  String get shuffle => isEn ? 'Shuffle' : 'Aleatorio';

  // Saludo por hora
  String greetingForHour(int hour) {
    if (hour >= 5 && hour < 12) {
      return isEn ? 'Good morning' : 'Buenos días';
    }
    if (hour >= 12 && hour < 20) {
      return isEn ? 'Good afternoon' : 'Buenas tardes';
    }
    return isEn ? 'Good evening' : 'Buenas noches';
  }

  // Búsqueda
  String get searchPlaceholder => isEn
      ? 'Search songs, artists, albums or folders'
      : 'Buscar canciones, artistas, álbumes o carpetas';
  String get searchEmptyTitle =>
      isEn ? "We couldn't find that song." : 'No encontramos esa canción.';
  String get searchEmptySubtitle => isEn
      ? 'Try searching by artist name, album or folder.'
      : 'Intenta buscar por el nombre del artista o álbum.';
  String get recentSearches => isEn ? 'Recent searches' : 'Búsquedas recientes';
  String get clearHistory => isEn ? 'Clear all' : 'Borrar todo';
  String get exploreCategories =>
      isEn ? 'Explore your music' : 'Explora tu música';

  // Acciones comunes
  String get playNow => isEn ? 'Play now' : 'Reproducir';
  String get playNext => isEn ? 'Play next' : 'Reproducir a continuación';
  String get addToQueue => isEn ? 'Add to queue' : 'Agregar a la cola';
  String get addToPlaylist => isEn ? 'Add to playlist' : 'Agregar a playlist';
  String get addToFavorites =>
      isEn ? 'Add to favorites' : 'Agregar a favoritos';
  String get removeFromFavorites =>
      isEn ? 'Remove from favorites' : 'Quitar de favoritos';
  String get trackInfo => isEn ? 'Track details' : 'Información';
  String get shareSong => isEn ? 'Share song' : 'Compartir canción';
  String get shareInfo => isEn ? 'Share details' : 'Compartir información';
  String get shuffleAll => isEn ? 'Shuffle mix' : 'Mezcla aleatoria';
  String get save => isEn ? 'Save' : 'Guardar';
  String get cancel => isEn ? 'Cancel' : 'Cancelar';
  String get restoreDefaults =>
      isEn ? 'Restore defaults' : 'Restaurar predeterminados';

  // Premium
  String get premiumFreeTag =>
      isEn ? 'Premium · Free for now' : 'Premium · Gratis por ahora';

  // Reproductor
  String get queueTitle => isEn ? 'Playback queue' : 'Cola de reproducción';
  String get lyricsTitle => isEn ? 'Lyrics' : 'Letras';
  String get equalizerTitle =>
      isEn ? 'Audio & Equalizer' : 'Audio y Ecualizador';
  String get sleepTimerTitle =>
      isEn ? 'Sleep timer' : 'Temporizador de apagado';
  String get drivingModeTitle => isEn ? 'Driving mode' : 'Modo conducción';
  String get touchLockTitle => isEn ? 'Touch lock' : 'Bloqueo táctil';
  String get swipeHintText => isEn
      ? 'Swipe up or down to switch tracks'
      : 'Desliza arriba o abajo para cambiar de canción';
}
