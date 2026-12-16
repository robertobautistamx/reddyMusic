import 'package:flutter_riverpod/flutter_riverpod.dart';

enum PremiumCategory {
  soundAndStats(
    'Sonido y tu música',
    'Mejora el audio y conoce tus hábitos musicales.',
  ),
  appearance(
    'Apariencia y reproductor',
    'Adapta temas, colores, portadas y diseños a tu estilo.',
  ),
  motionAndVisuals(
    'Visuales y fluidez',
    'Efectos ligeros optimizados para cuidar tu batería.',
  );

  const PremiumCategory(this.title, this.subtitle);

  final String title;
  final String subtitle;
}

enum PremiumFeature {
  advancedAnimations(
    'Animaciones avanzadas',
    'Transiciones suaves y fluidas pensadas para 60/120 fps.',
    PremiumCategory.motionAndVisuals,
  ),
  scrollEffects(
    'Efectos al deslizar',
    '6 efectos ligeros al moverte por tus listas y secciones.',
    PremiumCategory.motionAndVisuals,
  ),
  exclusiveThemes(
    'Temas exclusivos',
    'Paletas como AMOLED negro puro, Océano, Esmeralda y Lavanda.',
    PremiumCategory.appearance,
  ),
  advancedColors(
    'Colores a tu medida',
    'Rueda cromática, HEX/RGB y colores independientes por sección.',
    PremiumCategory.appearance,
  ),
  musicVisualizers(
    'Visualizadores musicales',
    '5 estilos ligeros a 30 fps con pausa automática para ahorrar batería.',
    PremiumCategory.motionAndVisuals,
  ),
  specialPlayerDesigns(
    'Diseños del reproductor',
    '8 estilos curados: Vinilo giratorio, CD, AMOLED, Letras y más.',
    PremiumCategory.appearance,
  ),
  animatedBackgrounds(
    'Fondos según la portada',
    'Extrae colores de cada carátula manteniendo texto siempre legible.',
    PremiumCategory.appearance,
  ),
  coverStyles(
    'Biblioteca y portadas 1:1',
    '7 vistas de biblioteca y editor de carátulas estándar 600×600 px.',
    PremiumCategory.appearance,
  ),
  effects3D(
    'Efectos ligeros de profundidad',
    'Transiciones suaves optimizadas para fluidez sin drenar batería.',
    PremiumCategory.motionAndVisuals,
  ),
  advancedMiniPlayer(
    'Mini reproductor',
    '6 diseños (flotante, cápsula, compacto) con gestos táctiles.',
    PremiumCategory.appearance,
  ),
  detailedStatistics(
    'Reddy Pulse',
    'Tu pulso musical por día, semana, mes o año: Top 10, rachas y tarjeta.',
    PremiumCategory.soundAndStats,
  ),
  advancedAudio(
    'Ecualizador y audio avanzado',
    'Ecualizador multibanda, crossfade, velocidad, tono y bucle A–B.',
    PremiumCategory.soundAndStats,
  );

  const PremiumFeature(this.title, this.description, this.category);

  final String title;
  final String description;
  final PremiumCategory category;

  static const List<PremiumFeature> visibleFeatures = [
    PremiumFeature.advancedAudio,
    PremiumFeature.detailedStatistics,
    PremiumFeature.exclusiveThemes,
    PremiumFeature.advancedColors,
    PremiumFeature.specialPlayerDesigns,
    PremiumFeature.animatedBackgrounds,
    PremiumFeature.coverStyles,
    PremiumFeature.advancedMiniPlayer,
    PremiumFeature.musicVisualizers,
    PremiumFeature.advancedAnimations,
    PremiumFeature.scrollEffects,
  ];

  static List<PremiumFeature> forCategory(PremiumCategory category) {
    return [
      for (final feature in visibleFeatures)
        if (feature.category == category) feature,
    ];
  }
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
