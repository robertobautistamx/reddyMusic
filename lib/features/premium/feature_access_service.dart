import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Catálogo centralizado de funcionalidades del apartado Premium.
///
/// Por decisión del producto, **todas están desbloqueadas gratuitamente**
/// ("Premium · Gratis por ahora"), con arquitectura preparada para gestión
/// centralizada futura sin dispersar condicionales por la interfaz.
enum PremiumFeature {
  advancedAnimations(
    'Animaciones avanzadas',
    'Transiciones fluidas y curvas suaves en toda la navegación.',
  ),
  scrollEffects(
    'Efectos de desplazamiento',
    'Galería de 18 efectos de Motion Design configurables por pantalla.',
  ),
  exclusiveThemes(
    'Temas exclusivos',
    'Paletas curadas como AMOLED negro puro, Océano, Esmeralda y Lavanda.',
  ),
  advancedColors(
    'Colores personalizados avanzados',
    'Rueda cromática HSV, HEX/RGB, 11 roles independientes y exportación JSON.',
  ),
  musicVisualizers(
    'Visualizadores musicales',
    '8 visualizadores configurables en color, velocidad, intensidad y posición.',
  ),
  specialPlayerDesigns(
    'Diseños especiales del reproductor',
    '12 estilos incluyendo Vinilo giratorio, CD, Casete retro y Cristal.',
  ),
  animatedBackgrounds(
    'Fondos dinámicos y desenfocados',
    'Colores extraídos automáticamente de cada portada con transición suave.',
  ),
  coverStyles(
    'Estilos de portadas y cuadrículas',
    '13 modos de biblioteca, Cover Flow 3D y configuración por sección.',
  ),
  effects3D(
    'Efectos 3D',
    'Perspectiva tridimensional en Cover Flow, Carrusel 3D y Cubo 3D.',
  ),
  advancedMiniPlayer(
    'Mini reproductor personalizable',
    '7 diseños (flotante, cápsula, transparente, dinámico) y gestos táctiles.',
  ),
  detailedStatistics(
    'Estadísticas detalladas',
    'Filtros por día/semana/mes/año, Top 10, gráficos y resumen compartible.',
  ),
  advancedAudio(
    'Audio avanzado compatible',
    'Ecualizador multibanda nativo, crossfade, velocidad, tono y bucle A–B.',
  );

  const PremiumFeature(this.title, this.description);

  final String title;
  final String description;
}

/// Servicio centralizado de acceso a funcionalidades Premium.
class FeatureAccessService {
  const FeatureAccessService();

  /// Todas las funciones Premium están habilitadas gratuitamente por ahora.
  bool get isFreePreviewActive => true;

  /// Punto único de evaluación de permisos (evita condicionales dispersos).
  bool isFeatureEnabled(PremiumFeature feature) => true;

  String get badgeLabel => 'Premium · Gratis por ahora';
}

final featureAccessServiceProvider = Provider<FeatureAccessService>(
  (ref) => const FeatureAccessService(),
);
