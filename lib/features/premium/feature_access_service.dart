import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PremiumFeature {
  advancedAnimations(
    'Animaciones avanzadas',
    'Transiciones fluidas y curvas suaves optimizadas a 60/120 fps.',
  ),
  scrollEffects(
    'Efectos de desplazamiento',
    '6 efectos ligeros de movimiento configurables por pantalla.',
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
    '5 visualizadores ligeros a 30 fps con pausa automática y ahorro de batería.',
  ),
  specialPlayerDesigns(
    'Diseños especiales del reproductor',
    '8 estilos curados incluyendo Vinilo giratorio, CD, AMOLED y Letras.',
  ),
  animatedBackgrounds(
    'Fondos dinámicos de portada',
    'Colores extraídos automáticamente de cada carátula con contraste WCAG.',
  ),
  coverStyles(
    'Estilos de biblioteca y portadas',
    '7 modos de visualización por sección y editor de carátulas 1:1 (600×600).',
  ),
  effects3D(
    'Efectos ligeros de profundidad',
    'Transiciones suaves optimizadas para fluidez sin drenar batería.',
  ),
  advancedMiniPlayer(
    'Mini reproductor personalizable',
    '6 diseños (flotante, cápsula, compacto, dinámico) y gestos táctiles.',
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

  static const List<PremiumFeature> visibleFeatures = [
    PremiumFeature.exclusiveThemes,
    PremiumFeature.advancedColors,
    PremiumFeature.specialPlayerDesigns,
    PremiumFeature.advancedAudio,
    PremiumFeature.detailedStatistics,
    PremiumFeature.musicVisualizers,
    PremiumFeature.animatedBackgrounds,
    PremiumFeature.coverStyles,
    PremiumFeature.advancedMiniPlayer,
    PremiumFeature.advancedAnimations,
    PremiumFeature.scrollEffects,
  ];
}

class FeatureAccessService {
  const FeatureAccessService();

  bool get isFreePreviewActive => true;

  bool isFeatureEnabled(PremiumFeature feature) => true;

  String get badgeLabel => 'Premium · Gratis por ahora';
}

final featureAccessServiceProvider = Provider<FeatureAccessService>(
  (ref) => const FeatureAccessService(),
);
