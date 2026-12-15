import 'package:flutter/foundation.dart';

/// Utilidad ligera para identificar la plataforma actual de forma segura
/// (compatible tanto en ejecución real como en pruebas de widgets).
abstract final class DevicePlatform {
  /// Clave estandarizada que se guardará en `PlaybackEvents.deviceType`
  /// para calcular la comparativa PC vs. Celular en el Wrapped.
  static String get deviceTypeKey {
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows => 'windows',
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'other',
    };
  }

  /// Nombre legible de la plataforma actual para mostrar en la interfaz.
  static String get displayName {
    return switch (defaultTargetPlatform) {
      TargetPlatform.windows => 'Windows Desktop',
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Otro dispositivo',
    };
  }

  /// Indica si el equipo actual es un entorno de escritorio.
  static bool get isDesktop {
    return defaultTargetPlatform == TargetPlatform.windows ||
        defaultTargetPlatform == TargetPlatform.macOS ||
        defaultTargetPlatform == TargetPlatform.linux;
  }
}
