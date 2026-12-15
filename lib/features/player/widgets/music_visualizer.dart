import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../personalization/models/personalization_models.dart';

/// Visualizador musical estilizado de 8 estilos seleccionables.
///
/// NOTA TÉCNICA TRANSPARENTE:
/// Esta visualización es una animación estilizada reactiva al estado de
/// reproducción y tempo visual (no solicita permiso de micrófono ni captura
/// audio del sistema). Se detiene automáticamente al pausar la música, al
/// pasar la app a segundo plano o cuando el modo rendimiento está activo.
class MusicVisualizerWidget extends StatefulWidget {
  const MusicVisualizerWidget({
    super.key,
    required this.prefs,
    required this.isPlaying,
    required this.accentColor,
    this.secondaryColor,
    this.reduceMotion = false,
    this.heightOverride,
  });

  final VisualizerPreferences prefs;
  final bool isPlaying;
  final Color accentColor;
  final Color? secondaryColor;
  final bool reduceMotion;
  final double? heightOverride;

  @override
  State<MusicVisualizerWidget> createState() => _MusicVisualizerWidgetState();
}

class _MusicVisualizerWidgetState extends State<MusicVisualizerWidget>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _controller;
  bool _inForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: _durationForSpeed(widget.prefs.speed),
    );
    _syncTicker();
  }

  Duration _durationForSpeed(double speed) {
    final ms = (2400 / speed.clamp(0.4, 2.0)).round().clamp(800, 5000);
    return Duration(milliseconds: ms);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  @override
  void didUpdateWidget(covariant MusicVisualizerWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prefs.speed != widget.prefs.speed) {
      _controller.duration = _durationForSpeed(widget.prefs.speed);
    }
    _syncTicker();
  }

  void _syncTicker() {
    final shouldRun = widget.isPlaying && _inForeground && !widget.reduceMotion;
    if (shouldRun) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else {
      if (_controller.isAnimating) {
        _controller.stop();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.heightOverride ?? widget.prefs.height;
    final primary = widget.prefs.customColor != null
        ? Color(widget.prefs.customColor!)
        : widget.accentColor;
    final secondary = widget.secondaryColor ?? primary.withAlpha(150);

    return RepaintBoundary(
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _VisualizerPainter(
                style: widget.prefs.style,
                phase: _controller.value * 2 * math.pi,
                active: widget.isPlaying && !widget.reduceMotion,
                primaryColor: primary.withValues(alpha: widget.prefs.opacity),
                secondaryColor: secondary.withValues(
                  alpha: widget.prefs.opacity * 0.65,
                ),
                intensity: widget.prefs.intensity,
                sensitivity: widget.prefs.sensitivity,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VisualizerPainter extends CustomPainter {
  const _VisualizerPainter({
    required this.style,
    required this.phase,
    required this.active,
    required this.primaryColor,
    required this.secondaryColor,
    required this.intensity,
    required this.sensitivity,
  });

  final VisualizerStyle style;
  final double phase;
  final bool active;
  final Color primaryColor;
  final Color secondaryColor;
  final double intensity;
  final double sensitivity;

  double _energy(int idx, int count) {
    if (!active) return 0.14;
    final norm = idx / math.max(1, count - 1);
    final envelope = 0.55 + 0.45 * math.sin(norm * math.pi);
    final waveA = math.sin(phase * 2.0 + idx * 0.65);
    final waveB = math.cos(phase * 3.0 - idx * 1.15);
    final raw = ((waveA * 0.55 + waveB * 0.45) * 0.5 + 0.5) * envelope;
    return (0.14 + raw * 0.86 * intensity * (0.6 + 0.4 * sensitivity)).clamp(
      0.08,
      1.0,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    switch (style) {
      case VisualizerStyle.frequencyBars:
        _paintBars(canvas, size, barCount: 28, minimal: false);
      case VisualizerStyle.minimalSpectrum:
        _paintBars(canvas, size, barCount: 20, minimal: true);
      case VisualizerStyle.waves:
        _paintWaves(canvas, size, neon: false);
      case VisualizerStyle.neonWaves:
        _paintWaves(canvas, size, neon: true);
      case VisualizerStyle.circularSpectrum:
        _paintCircular(canvas, size);
      case VisualizerStyle.particles:
        _paintParticles(canvas, size);
      case VisualizerStyle.dynamicLines:
        _paintDynamicLines(canvas, size);
      case VisualizerStyle.coverPulse:
        _paintPulse(canvas, size);
    }
  }

  void _paintBars(
    Canvas canvas,
    Size size, {
    required int barCount,
    required bool minimal,
  }) {
    final gap = minimal ? 6.0 : 4.0;
    final barWidth = ((size.width - gap * (barCount - 1)) / barCount).clamp(
      2.0,
      14.0,
    );
    final paint = Paint()
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.bottomCenter,
        end: Alignment.topCenter,
        colors: [primaryColor, secondaryColor],
      ).createShader(Offset.zero & size);

    for (var i = 0; i < barCount; i++) {
      final h = size.height * _energy(i, barCount) * (minimal ? 0.65 : 0.94);
      final left = i * (barWidth + gap);
      final top = minimal ? (size.height - h) / 2 : size.height - h;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, top, barWidth, h),
          Radius.circular(minimal ? barWidth / 2 : 3),
        ),
        paint,
      );
    }
  }

  void _paintWaves(Canvas canvas, Size size, {required bool neon}) {
    final layers = neon ? 3 : 2;
    final strokePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = neon ? 2.4 : 2.0;
    final glowPaint = neon
        ? (Paint()
            ..style = PaintingStyle.stroke
            ..color = primaryColor.withValues(alpha: 0.24)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6))
        : null;

    for (var layer = 0; layer < layers; layer++) {
      final path = Path();
      final midY = size.height * 0.5;
      final amp =
          size.height *
          0.34 *
          intensity *
          (active ? 1.0 : 0.2) *
          (1.0 - layer * 0.22);
      final freq = 2.0 + layer * 0.9;
      for (var x = 0.0; x <= size.width; x += 4) {
        final t = x / math.max(1.0, size.width);
        final y =
            midY +
            math.sin(t * math.pi * 2 * freq + phase * (1 + layer * 0.4)) *
                amp *
                math.sin(t * math.pi);
        if (x == 0) {
          path.moveTo(x, y);
        } else {
          path.lineTo(x, y);
        }
      }
      if (glowPaint != null) {
        glowPaint.strokeWidth = 6.0 - layer;
        canvas.drawPath(path, glowPaint);
      }
      strokePaint.color = layer == 0 ? primaryColor : secondaryColor;
      canvas.drawPath(path, strokePaint);
    }
  }

  void _paintCircular(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseR = math.min(size.width, size.height) * 0.26;
    const rays = 36;
    final paint = Paint()
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..color = primaryColor;

    for (var i = 0; i < rays; i++) {
      final angle = (i / rays) * math.pi * 2 + phase * 0.25;
      final cosA = math.cos(angle);
      final sinA = math.sin(angle);
      final len = baseR * 0.95 * _energy(i, rays);
      final p1 = Offset(center.dx + cosA * baseR, center.dy + sinA * baseR);
      final p2 = Offset(
        center.dx + cosA * (baseR + len),
        center.dy + sinA * (baseR + len),
      );
      canvas.drawLine(p1, p2, paint);
    }
  }

  void _paintParticles(Canvas canvas, Size size) {
    const count = 26;
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final t = i / count;
      final x = t * size.width;
      final e = _energy(i, count);
      final y =
          size.height * (0.85 - e * 0.72) +
          math.sin(phase * 2 + i) * (active ? 5 : 0);
      final r = (2.5 + e * 5.0 * intensity).clamp(2.0, 8.0);
      paint.color = i.isEven ? primaryColor : secondaryColor;
      canvas.drawCircle(Offset(x, y), r, paint);
    }
  }

  void _paintDynamicLines(Canvas canvas, Size size) {
    const lines = 7;
    final paint = Paint()
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < lines; i++) {
      final y = (i + 1) * size.height / (lines + 1);
      final e = _energy(i, lines);
      final span = size.width * (0.25 + e * 0.72);
      final left = (size.width - span) / 2;
      paint.color = i.isEven ? primaryColor : secondaryColor;
      canvas.drawLine(Offset(left, y), Offset(left + span, y), paint);
    }
  }

  void _paintPulse(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = math.min(size.width, size.height) * 0.46;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    for (var ring = 0; ring < 3; ring++) {
      final progress = ((phase / (2 * math.pi)) + ring / 3) % 1.0;
      final radius = maxR * (0.35 + (active ? progress : 0.25) * 0.65);
      final alpha = active ? (1.0 - progress) * 0.65 : 0.2;
      paint.color = primaryColor.withValues(alpha: alpha.clamp(0.05, 0.8));
      canvas.drawCircle(center, radius, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _VisualizerPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.style != style ||
        oldDelegate.active != active ||
        oldDelegate.primaryColor != primaryColor ||
        oldDelegate.intensity != intensity ||
        oldDelegate.sensitivity != sensitivity;
  }
}
