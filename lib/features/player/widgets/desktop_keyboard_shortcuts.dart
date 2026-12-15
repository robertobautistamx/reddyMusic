import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/player_provider.dart';
import '../../../core/platform/device_platform.dart';

/// Atajos de teclado globales pensados para Windows Desktop (y escritorio):
/// - `Espacio`: Play / Pausa
/// - `Flecha Derecha`: Adelantar 10 s (`Ctrl + Flecha Derecha`: Siguiente canción)
/// - `Flecha Izquierda`: Retroceder 10 s (`Ctrl + Flecha Izquierda`: Canción anterior)
/// - `Ctrl + Flecha Arriba / Abajo`: Subir / bajar volumen
///
/// Se desactiva automáticamente cuando el usuario está escribiendo en un campo
/// de texto (como el buscador de la Biblioteca).
class DesktopKeyboardShortcuts extends ConsumerStatefulWidget {
  const DesktopKeyboardShortcuts({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<DesktopKeyboardShortcuts> createState() =>
      _DesktopKeyboardShortcutsState();
}

class _DesktopKeyboardShortcutsState
    extends ConsumerState<DesktopKeyboardShortcuts> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKeyEvent);
    super.dispose();
  }

  bool _handleKeyEvent(KeyEvent event) {
    if (!DevicePlatform.isDesktop) return false;
    if (event is! KeyDownEvent) return false;

    // Nunca interceptar teclas si el foco está dentro de un campo de texto.
    final focusedContext = FocusManager.instance.primaryFocus?.context;
    if (focusedContext != null && focusedContext.widget is EditableText) {
      return false;
    }

    final handler = ref.read(audioHandlerProvider);
    if (!handler.uiState.hasTrack) return false;

    final isControlPressed = HardwareKeyboard.instance.isControlPressed;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.space) {
      unawaited(handler.togglePlayPause());
      return true;
    }

    if (key == LogicalKeyboardKey.arrowRight) {
      if (isControlPressed) {
        unawaited(handler.skipToNext());
      } else {
        unawaited(handler.seekRelative(const Duration(seconds: 10)));
      }
      return true;
    }

    if (key == LogicalKeyboardKey.arrowLeft) {
      if (isControlPressed) {
        unawaited(handler.skipToPrevious());
      } else {
        unawaited(handler.seekRelative(const Duration(seconds: -10)));
      }
      return true;
    }

    if (isControlPressed && key == LogicalKeyboardKey.arrowUp) {
      unawaited(handler.setVolume(handler.uiState.volume + 0.05));
      return true;
    }

    if (isControlPressed && key == LogicalKeyboardKey.arrowDown) {
      unawaited(handler.setVolume(handler.uiState.volume - 0.05));
      return true;
    }

    return false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
