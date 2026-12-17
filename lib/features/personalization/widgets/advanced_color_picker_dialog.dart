import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/personalization_provider.dart';

Future<Color?> showAdvancedColorPickerDialog(
  BuildContext context, {
  required Color initialColor,
  required String title,
  bool allowAlpha = false,
  List<int> recentColors = const [],
  List<int> favoriteColors = const [],
  ValueChanged<int>? onToggleFavorite,
}) {
  return showDialog<Color>(
    context: context,
    builder: (_) => _AdvancedColorPickerDialog(
      initialColor: initialColor,
      title: title,
      allowAlpha: allowAlpha,
      recentColors: recentColors,
      favoriteColors: favoriteColors,
      onToggleFavorite: onToggleFavorite,
    ),
  );
}

class _AdvancedColorPickerDialog extends ConsumerStatefulWidget {
  const _AdvancedColorPickerDialog({
    required this.initialColor,
    required this.title,
    required this.allowAlpha,
    required this.recentColors,
    required this.favoriteColors,
    this.onToggleFavorite,
  });

  final Color initialColor;
  final String title;
  final bool allowAlpha;
  final List<int> recentColors;
  final List<int> favoriteColors;
  final ValueChanged<int>? onToggleFavorite;

  @override
  ConsumerState<_AdvancedColorPickerDialog> createState() =>
      _AdvancedColorPickerDialogState();
}

class _AdvancedColorPickerDialogState
    extends ConsumerState<_AdvancedColorPickerDialog> {
  static const List<List<int>> _curatedPalettes = [
    [0xFFE0483E, 0xFFF37A3A, 0xFFE9B949, 0xFF1DB981, 0xFF2B8CEE, 0xFF9C6BFF],
    [0xFF101116, 0xFF000000, 0xFF1A1C20, 0xFF0A1420, 0xFF120E1D, 0xFFF6F5F3],
    [0xFFD96B96, 0xFFFF3B4E, 0xFF3A7BFF, 0xFF7B61FF, 0xFF00B8D4, 0xFF64DD17],
  ];

  late HSVColor _hsv;
  late double _alpha;
  late TextEditingController _hexController;
  late Set<int> _favorites;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(widget.initialColor);
    _alpha = widget.allowAlpha ? widget.initialColor.a : 1.0;
    _favorites = Set<int>.of(widget.favoriteColors);
    _hexController = TextEditingController(text: _formatHex(_currentColor));
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  Color get _currentColor => _hsv.toColor().withValues(alpha: _alpha);

  String _formatHex(Color c) {
    final argb = c.toARGB32();
    return widget.allowAlpha
        ? '#${argb.toRadixString(16).padLeft(8, '0').toUpperCase()}'
        : '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
  }

  void _setFromColor(Color c) {
    setState(() {
      _hsv = HSVColor.fromColor(c);
      _alpha = widget.allowAlpha ? c.a : 1.0;
      _hexController.text = _formatHex(_currentColor);
    });
  }

  void _updateHexText() {
    _hexController.text = _formatHex(_currentColor);
  }

  void _onHexSubmitted(String raw) {
    final clean = raw.trim().replaceFirst('#', '');
    if (clean.length != 6 && clean.length != 8) return;
    final parsed = int.tryParse(
      clean.length == 6 ? 'FF$clean' : clean,
      radix: 16,
    );
    if (parsed == null) return;
    _setFromColor(Color(parsed));
  }

  @override
  Widget build(BuildContext context) {
    final strings = ref.watch(appStringsProvider);
    final color = _currentColor;
    final argb = color.toARGB32();
    final r = (color.r * 255).round();
    final g = (color.g * 255).round();
    final b = (color.b * 255).round();
    final isFav = _favorites.contains(argb);

    return AlertDialog(
      title: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: isFav
                ? strings.tr('Quitar de favoritos', 'Remove from favorites')
                : strings.tr('Guardar color favorito', 'Save favorite color'),
            icon: Icon(
              isFav ? Icons.star_rounded : Icons.star_border_rounded,
              color: isFav ? Colors.amber : null,
            ),
            onPressed: () {
              setState(() {
                if (isFav) {
                  _favorites.remove(argb);
                } else {
                  _favorites.add(argb);
                }
              });
              widget.onToggleFavorite?.call(argb);
            },
          ),
        ],
      ),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: _ColorWheel(
                  hue: _hsv.hue,
                  saturation: _hsv.saturation,
                  value: _hsv.value,
                  onChanged: (h, s) {
                    setState(() {
                      _hsv = _hsv.withHue(h).withSaturation(s);
                      _updateHexText();
                    });
                  },
                ),
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _hexController,
                      decoration: InputDecoration(
                        labelText: strings.tr('Código HEX', 'HEX code'),
                        isDense: true,
                        border: const OutlineInputBorder(),
                      ),
                      onSubmitted: _onHexSubmitted,
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: () => _onHexSubmitted(_hexController.text),
                    child: Text(strings.tr('Aplicar', 'Apply')),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              _LabeledSlider(
                label: strings.tr('Brillo', 'Brightness'),
                value: _hsv.value,
                max: 1.0,
                display: '${(_hsv.value * 100).round()}%',
                onChanged: (v) {
                  setState(() {
                    _hsv = _hsv.withValue(v);
                    _updateHexText();
                  });
                },
              ),
              _LabeledSlider(
                label: strings.tr('Saturación', 'Saturation'),
                value: _hsv.saturation,
                max: 1.0,
                display: '${(_hsv.saturation * 100).round()}%',
                onChanged: (v) {
                  setState(() {
                    _hsv = _hsv.withSaturation(v);
                    _updateHexText();
                  });
                },
              ),
              if (widget.allowAlpha)
                _LabeledSlider(
                  label: strings.tr('Opacidad', 'Opacity'),
                  value: _alpha,
                  max: 1.0,
                  display: '${(_alpha * 100).round()}%',
                  onChanged: (v) {
                    setState(() {
                      _alpha = v;
                      _updateHexText();
                    });
                  },
                ),

              const Divider(height: 18),
              _LabeledSlider(
                label: 'R',
                value: r.toDouble(),
                max: 255,
                display: '$r',
                activeColor: Colors.redAccent,
                onChanged: (v) => _setFromColor(
                  Color.fromARGB((_alpha * 255).round(), v.round(), g, b),
                ),
              ),
              _LabeledSlider(
                label: 'G',
                value: g.toDouble(),
                max: 255,
                display: '$g',
                activeColor: Colors.green,
                onChanged: (v) => _setFromColor(
                  Color.fromARGB((_alpha * 255).round(), r, v.round(), b),
                ),
              ),
              _LabeledSlider(
                label: 'B',
                value: b.toDouble(),
                max: 255,
                display: '$b',
                activeColor: Colors.blueAccent,
                onChanged: (v) => _setFromColor(
                  Color.fromARGB((_alpha * 255).round(), r, g, v.round()),
                ),
              ),

              if (widget.recentColors.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  strings.tr('Recientes', 'Recent'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                _ColorSwatchesRow(
                  colors: widget.recentColors,
                  onPick: _setFromColor,
                ),
              ],
              if (_favorites.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  strings.tr('Favoritos', 'Favorites'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                _ColorSwatchesRow(
                  colors: _favorites.toList(),
                  onPick: _setFromColor,
                ),
              ],
              const SizedBox(height: 10),
              Text(
                strings.tr('Paletas recomendadas', 'Recommended palettes'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              for (final palette in _curatedPalettes) ...[
                _ColorSwatchesRow(colors: palette, onPick: _setFromColor),
                const SizedBox(height: 6),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.tr('Cancelar', 'Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_currentColor),
          child: Text(strings.tr('Elegir color', 'Choose color')),
        ),
      ],
    );
  }
}

class _ColorWheel extends StatelessWidget {
  const _ColorWheel({
    required this.hue,
    required this.saturation,
    required this.value,
    required this.onChanged,
  });

  final double hue;
  final double saturation;
  final double value;
  final void Function(double hue, double saturation) onChanged;

  void _handleTouch(Offset localPos, double size) {
    final radius = size / 2;
    final dx = localPos.dx - radius;
    final dy = localPos.dy - radius;
    final dist = math.sqrt(dx * dx + dy * dy);
    final sat = (dist / radius).clamp(0.0, 1.0);
    var angle = math.atan2(dy, dx) * 180 / math.pi;
    if (angle < 0) angle += 360;
    onChanged(angle, sat);
  }

  @override
  Widget build(BuildContext context) {
    const size = 184.0;
    final rad = hue * math.pi / 180;
    final r = (size / 2) * saturation;
    final thumbX = size / 2 + math.cos(rad) * r;
    final thumbY = size / 2 + math.sin(rad) * r;

    return GestureDetector(
      onPanDown: (d) => _handleTouch(d.localPosition, size),
      onPanUpdate: (d) => _handleTouch(d.localPosition, size),
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          children: [
            CustomPaint(
              size: const Size(size, size),
              painter: _ColorWheelPainter(brightness: value),
            ),
            Positioned(
              left: thumbX - 9,
              top: thumbY - 9,
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: HSVColor.fromAHSV(1, hue, saturation, value).toColor(),
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: const [
                    BoxShadow(color: Colors.black45, blurRadius: 4),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ColorWheelPainter extends CustomPainter {
  const _ColorWheelPainter({required this.brightness});
  final double brightness;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final sweep = SweepGradient(
      colors: [
        for (var h = 0.0; h <= 360.0; h += 30.0)
          HSVColor.fromAHSV(1, h % 360, 1, brightness).toColor(),
      ],
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = sweep.createShader(rect),
    );

    final radial = RadialGradient(
      colors: [
        HSVColor.fromAHSV(1, 0, 0, brightness).toColor(),
        Colors.transparent,
      ],
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()..shader = radial.createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _ColorWheelPainter oldDelegate) =>
      oldDelegate.brightness != brightness;
}

class _LabeledSlider extends StatelessWidget {
  const _LabeledSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.display,
    required this.onChanged,
    this.activeColor,
  });

  final String label;
  final double value;
  final double max;
  final String display;
  final ValueChanged<double> onChanged;
  final Color? activeColor;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 68,
          child: Text(label, style: const TextStyle(fontSize: 12)),
        ),
        Expanded(
          child: Slider(
            value: value.clamp(0, max),
            min: 0,
            max: max,
            activeColor: activeColor,
            onChanged: onChanged,
          ),
        ),
        SizedBox(
          width: 40,
          child: Text(
            display,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _ColorSwatchesRow extends StatelessWidget {
  const _ColorSwatchesRow({required this.colors, required this.onPick});

  final List<int> colors;
  final ValueChanged<Color> onPick;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final val in colors)
          GestureDetector(
            onTap: () => onPick(Color(val)),
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: Color(val),
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
