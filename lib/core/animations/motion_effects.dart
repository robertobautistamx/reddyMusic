import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

import '../../features/personalization/models/personalization_models.dart';

/// Motor central de Motion Design y los 18 efectos de scroll / transición.
///
/// Respeta automáticamente:
/// - La preferencia del sistema `MediaQuery.disableAnimationsOf(context)`.
/// - El modo rendimiento / ahorro de batería de Reddy Music.
/// - Los parámetros configurables: intensidad, velocidad, duración, dirección,
///   profundidad y desenfoque.
abstract final class MotionEffects {
  /// Construye una transición para [AnimatedSwitcher] o vistas de cambio de pista
  /// aplicando cualquiera de los 18 [ScrollEffectType].
  static Widget buildTransition({
    required BuildContext context,
    required ScrollEffectType effect,
    required MotionPreferences prefs,
    required Animation<double> animation,
    required Widget child,
    bool reduceMotion = false,
  }) {
    final disableSystem = MediaQuery.disableAnimationsOf(context);
    if (disableSystem || reduceMotion || effect == ScrollEffectType.none) {
      return child;
    }

    final intensity = prefs.intensity.clamp(0.05, 1.0);
    final depth = prefs.depth.clamp(0.0, 1.0);
    final dir = prefs.reverseDirection ? -1.0 : 1.0;

    return AnimatedBuilder(
      animation: animation,
      child: child,
      builder: (context, builtChild) {
        final t = Curves.easeOutCubic.transform(
          animation.value.clamp(0.0, 1.0),
        );
        final inv = 1.0 - t;

        switch (effect) {
          case ScrollEffectType.classic:
          case ScrollEffectType.minimal:
            return FadeTransition(
              opacity: animation,
              child: Transform.translate(
                offset: Offset(0, inv * 10 * intensity * dir),
                child: builtChild,
              ),
            );

          case ScrollEffectType.cascade:
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, inv * 28 * intensity * dir),
                child: builtChild,
              ),
            );

          case ScrollEffectType.fade:
            return Opacity(opacity: t, child: builtChild);

          case ScrollEffectType.scale:
            final s = 1.0 - (0.12 * intensity * inv);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.scale(scale: s, child: builtChild),
            );

          case ScrollEffectType.parallax:
            return Opacity(
              opacity: (0.4 + 0.6 * t).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(inv * 42 * intensity * dir, 0),
                child: builtChild,
              ),
            );

          case ScrollEffectType.stack:
            final s = 0.88 + 0.12 * t;
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, inv * 32 * intensity * dir),
                child: Transform.scale(scale: s, child: builtChild),
              ),
            );

          case ScrollEffectType.coverFlow:
            final angle = inv * 0.65 * intensity * dir;
            final matrix = Matrix4.identity()
              ..setEntry(3, 2, 0.0014 * (0.5 + depth))
              ..rotateY(angle);
            return Opacity(
              opacity: (0.35 + 0.65 * t).clamp(0.0, 1.0),
              child: Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: builtChild,
              ),
            );

          case ScrollEffectType.carousel3d:
            final angle = inv * 0.9 * intensity * dir;
            final matrix = Matrix4.identity()
              ..setEntry(3, 2, 0.0018 * (0.4 + depth))
              ..rotateY(angle)
              ..multiply(
                Matrix4.diagonal3Values(0.86 + 0.14 * t, 0.86 + 0.14 * t, 1.0),
              );
            return Opacity(
              opacity: t,
              child: Transform(
                alignment: Alignment.center,
                transform: matrix,
                child: builtChild,
              ),
            );

          case ScrollEffectType.zoom:
            final s =
                0.72 +
                0.28 * t * (0.7 + 0.3 * intensity) +
                (1 - intensity) * 0.1;
            return Opacity(
              opacity: t,
              child: Transform.scale(
                scale: s.clamp(0.7, 1.0),
                child: builtChild,
              ),
            );

          case ScrollEffectType.blur:
            final sigma = inv * prefs.blurAmount * intensity * 0.45;
            if (sigma < 0.4) return Opacity(opacity: t, child: builtChild);
            return Opacity(
              opacity: t,
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                child: builtChild,
              ),
            );

          case ScrollEffectType.sideSlide:
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(inv * 56 * intensity * dir, 0),
                child: builtChild,
              ),
            );

          case ScrollEffectType.wave:
            final dx = math.sin(inv * math.pi) * 26 * intensity * dir;
            final dy = inv * 18 * intensity;
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(dx, dy),
                child: builtChild,
              ),
            );

          case ScrollEffectType.depth:
            final s = 1.0 - inv * (0.22 * (0.4 + depth));
            return Opacity(
              opacity: t,
              child: Transform.scale(
                scale: s.clamp(0.65, 1.0),
                child: Transform.translate(
                  offset: Offset(0, inv * 16 * depth * dir),
                  child: builtChild,
                ),
              ),
            );

          case ScrollEffectType.cube3d:
            final angle = inv * (math.pi / 2.6) * intensity * dir;
            final matrix = Matrix4.identity()
              ..setEntry(3, 2, 0.0018 * (0.5 + depth))
              ..rotateY(angle);
            return Opacity(
              opacity: (0.25 + 0.75 * t).clamp(0.0, 1.0),
              child: Transform(
                alignment: dir > 0
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                transform: matrix,
                child: builtChild,
              ),
            );

          case ScrollEffectType.blinds:
            return ClipRect(
              child: Align(
                alignment: dir > 0
                    ? Alignment.topCenter
                    : Alignment.bottomCenter,
                heightFactor: t.clamp(0.01, 1.0),
                child: builtChild,
              ),
            );

          case ScrollEffectType.vinylDisc:
            final turns = inv * 0.25 * intensity * dir;
            return Opacity(
              opacity: t,
              child: Transform.rotate(
                angle: turns * 2 * math.pi,
                child: Transform.scale(
                  scale: 0.85 + 0.15 * t,
                  child: builtChild,
                ),
              ),
            );

          case ScrollEffectType.none:
            return builtChild ?? const SizedBox.shrink();
        }
      },
    );
  }

  /// Aplica un efecto continuo basado en el desplazamiento relativo `delta`
  /// (`pageOffset - index`, típicamente en `[-1.5, 1.5]`) para `PageView.builder`.
  static Widget transformPageItem({
    required BuildContext context,
    required ScrollEffectType effect,
    required MotionPreferences prefs,
    required double delta,
    required Widget child,
    bool reduceMotion = false,
  }) {
    final disableSystem = MediaQuery.disableAnimationsOf(context);
    if (disableSystem || reduceMotion || effect == ScrollEffectType.none) {
      return child;
    }

    final clamped = delta.clamp(-1.5, 1.5);
    final absDelta = clamped.abs().clamp(0.0, 1.0);
    final intensity = prefs.intensity.clamp(0.05, 1.0);
    final depth = prefs.depth.clamp(0.0, 1.0);
    final sign = prefs.reverseDirection ? -1.0 : 1.0;

    switch (effect) {
      case ScrollEffectType.classic:
      case ScrollEffectType.minimal:
        return Opacity(
          opacity: (1.0 - absDelta * 0.2 * intensity).clamp(0.4, 1.0),
          child: child,
        );

      case ScrollEffectType.cascade:
        return Opacity(
          opacity: (1.0 - absDelta * 0.45 * intensity).clamp(0.2, 1.0),
          child: Transform.translate(
            offset: Offset(0, clamped * 24 * intensity * sign),
            child: child,
          ),
        );

      case ScrollEffectType.fade:
        return Opacity(
          opacity: (1.0 - absDelta * 0.85 * intensity).clamp(0.1, 1.0),
          child: child,
        );

      case ScrollEffectType.scale:
        final s = 1.0 - absDelta * 0.18 * intensity;
        return Opacity(
          opacity: (1.0 - absDelta * 0.35).clamp(0.4, 1.0),
          child: Transform.scale(scale: s, child: child),
        );

      case ScrollEffectType.parallax:
        return Transform.translate(
          offset: Offset(clamped * 36 * intensity * sign, 0),
          child: child,
        );

      case ScrollEffectType.stack:
        final s = 1.0 - absDelta * 0.14 * intensity;
        return Opacity(
          opacity: (1.0 - absDelta * 0.5).clamp(0.2, 1.0),
          child: Transform.translate(
            offset: Offset(0, -clamped * 28 * intensity * sign),
            child: Transform.scale(scale: s, child: child),
          ),
        );

      case ScrollEffectType.coverFlow:
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0014 * (0.4 + depth))
          ..rotateY(-clamped * 0.65 * intensity * sign);
        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: Transform.scale(
            scale: 1.0 - absDelta * 0.16 * intensity,
            child: child,
          ),
        );

      case ScrollEffectType.carousel3d:
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0018 * (0.5 + depth))
          ..rotateY(clamped * 0.85 * intensity * sign);
        return Transform(
          alignment: Alignment.center,
          transform: matrix,
          child: Opacity(
            opacity: (1.0 - absDelta * 0.35).clamp(0.35, 1.0),
            child: child,
          ),
        );

      case ScrollEffectType.zoom:
        final s = (1.0 - absDelta * 0.32 * intensity).clamp(0.65, 1.0);
        return Opacity(
          opacity: (1.0 - absDelta * 0.55).clamp(0.25, 1.0),
          child: Transform.scale(scale: s, child: child),
        );

      case ScrollEffectType.blur:
        final sigma = absDelta * prefs.blurAmount * intensity * 0.45;
        final faded = Opacity(
          opacity: (1.0 - absDelta * 0.4).clamp(0.3, 1.0),
          child: child,
        );
        if (sigma < 0.5) return faded;
        return ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: faded,
        );

      case ScrollEffectType.sideSlide:
        return Transform.translate(
          offset: Offset(clamped * 54 * intensity * sign, 0),
          child: Opacity(
            opacity: (1.0 - absDelta * 0.4).clamp(0.3, 1.0),
            child: child,
          ),
        );

      case ScrollEffectType.wave:
        final waveOffset = math.sin(clamped * math.pi) * 24 * intensity * sign;
        return Transform.translate(
          offset: Offset(waveOffset, absDelta * 12 * intensity),
          child: child,
        );

      case ScrollEffectType.depth:
        final s = 1.0 - absDelta * 0.24 * (0.3 + depth);
        return Opacity(
          opacity: (1.0 - absDelta * 0.55).clamp(0.2, 1.0),
          child: Transform.scale(scale: s, child: child),
        );

      case ScrollEffectType.cube3d:
        final angle = clamped * (math.pi / 3.2) * intensity * sign;
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0017 * (0.5 + depth))
          ..rotateY(angle);
        return Transform(
          alignment: clamped > 0 ? Alignment.centerLeft : Alignment.centerRight,
          transform: matrix,
          child: child,
        );

      case ScrollEffectType.blinds:
        final factor = (1.0 - absDelta * 0.65 * intensity).clamp(0.25, 1.0);
        return ClipRect(
          child: Align(
            heightFactor: factor,
            child: Opacity(opacity: factor, child: child),
          ),
        );

      case ScrollEffectType.vinylDisc:
        return Transform.rotate(
          angle: clamped * 0.6 * intensity * sign,
          child: Transform.scale(
            scale: 1.0 - absDelta * 0.14 * intensity,
            child: child,
          ),
        );

      case ScrollEffectType.none:
        return child;
    }
  }

  /// Crea una ruta de navegación con animación configurable (ej. abrir el reproductor).
  static PageRoute<T> buildPlayerRoute<T>({
    required WidgetBuilder builder,
    required MotionPreferences prefs,
    required bool reduceMotion,
  }) {
    if (reduceMotion || prefs.playerOpenEffect == ScrollEffectType.none) {
      return PageRouteBuilder<T>(
        pageBuilder: (context, _, _) => builder(context),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      );
    }

    final duration = prefs.effectiveDuration;
    return PageRouteBuilder<T>(
      transitionDuration: duration,
      reverseTransitionDuration: Duration(
        milliseconds: (duration.inMilliseconds * 0.85).round().clamp(120, 450),
      ),
      pageBuilder: (context, _, _) => builder(context),
      transitionsBuilder: (context, animation, _, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0, 0.12),
            end: Offset.zero,
          ).animate(curved),
          child: buildTransition(
            context: context,
            effect: prefs.playerOpenEffect,
            prefs: prefs,
            animation: curved,
            child: child,
            reduceMotion: reduceMotion,
          ),
        );
      },
    );
  }
}

/// Envuelve elementos de listas/cuadrículas con animación sutil de entrada en cascada
/// (solo para los primeros elementos visibles, evitando costo innecesario en listas de 10,000+).
class ScrollEffectItemWrapper extends StatelessWidget {
  const ScrollEffectItemWrapper({
    super.key,
    required this.index,
    required this.effect,
    required this.prefs,
    required this.reduceMotion,
    required this.child,
  });

  final int index;
  final ScrollEffectType effect;
  final MotionPreferences prefs;
  final bool reduceMotion;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion ||
        effect == ScrollEffectType.none ||
        effect == ScrollEffectType.classic ||
        MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    final delayFactor = effect == ScrollEffectType.cascade
        ? (index % 8) * 28
        : 0;
    final duration = Duration(
      milliseconds: (prefs.effectiveDuration.inMilliseconds + delayFactor)
          .clamp(120, 650),
    );

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: duration,
      curve: Curves.easeOutCubic,
      child: child,
      builder: (context, value, builtChild) {
        return MotionEffects.buildTransition(
          context: context,
          effect: effect,
          prefs: prefs,
          animation: AlwaysStoppedAnimation<double>(value),
          reduceMotion: reduceMotion,
          child: builtChild ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
