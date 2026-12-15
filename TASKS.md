# Reddy Music — Registro de Progreso y Auditoría (8 Fases)

Estado general: **Completado (Fases 1 a 8)**

---

## Auditoría General y Bugs Encontrados / Corregidos (Fase 1)

1. **Reconstrucciones globales a 5 Hz durante la reproducción (`PlayerUiState`)** — *Corregido:* Se separó `positionStream` (`playerPositionProvider`) del estado principal (`playerStateProvider`), evitando reconstruir listas, pantallas y portadas 5 veces por segundo.
2. **Condición de carrera al cambiar rápido de canción (`_loadAndPlayCurrentTrack`)** — *Corregido:* Se introdujo un token monotónico `_loadGeneration` en `ReddyAudioHandler` que descarta cargas obsoletas y evita reproducción simultánea accidental.
3. **E/S síncrona en el hilo UI al renderizar portadas (`TrackCover`)** — *Corregido:* Eliminado `File.existsSync()` en `build()`; se añadió caché acotada de rutas faltantes, `cacheWidth` ajustado al DPR y `gaplessPlayback: true`.
4. **Eliminación incorrecta de canciones duplicadas en la cola (`PlaybackQueue.removeAt`)** — *Corregido:* Reescrito para conservar índices exactos y soportar deshacer (`undoLastRemoval`) y eliminación múltiple (`removeMultiple`).
5. **Reanudación tras interrupciones de audio / llamadas** — *Corregido:* Gestión mediante `_pausedByInterruption` con `AudioSession`, diferenciando pausa manual del usuario vs. interrupción del sistema.
6. **Falta de persistencia y restauración de sesión** — *Corregido:* Guardado en SQLite de cola, pista actual, posición, shuffle, repeat, volumen y efectos; restauración pausada sin auto-reproducción forzada.
7. **Falta de acción de Favorito y Detener en notificación multimedia Android** — *Corregido:* Integración de `MediaAction.custom` (`toggleFavorite`) y `stop` sincronizados con SQLite y `MediaSession`, más íconos vectoriales nativos.
8. **Metadatos técnicos faltantes en biblioteca** — *Corregido:* Migración SQLite `v1 → v2` sin pérdida de datos (`bitrate`, `sampleRate`, `embeddedLyrics`, `fileModifiedAt`, `customCoverPath`, tablas `SearchHistory`, `ExcludedFolders`, `TrackLyrics`, `CustomThemes`).
9. **Desbordamientos en pantallas pequeñas (360×680) y texto accesible 1.2x** — *Corregido:* Detectados por pruebas de widgets en `PersonalizationScreen` (AppBar y tarjeta de vista previa) y `NowPlayingScreen` (barra de herramientas inferior) y resueltos con `Expanded`/`Flexible` y botones compactos.
10. **Archivo obsoleto `section_placeholder.dart` e imports no usados** — *Corregido:* Eliminados y limpiados (`0` errores y `0` warnings en `flutter analyze`).

---

## Progreso por Fases

- [x] **Fase 1:** Auditoría completa, corrección de bugs, estabilidad del motor de audio, migración SQLite v2 sin pérdida de datos.
- [x] **Fase 2:** Notificación multimedia nativa (`audio_service` / `MediaSession`), reproducción en segundo plano, pantalla de bloqueo, controles externos, foco de audio, persistencia de sesión, Widget de pantalla de inicio Android y Accesos Rápidos (`shortcuts.xml`).
- [x] **Fase 3:** Rediseño visual minimalista, navegación moderna (**Inicio · Buscar · Biblioteca · Favoritos** + acceso superior a Playlists, Estadísticas, Personalización, Premium y Ajustes), Pantalla de Inicio Inteligente (12 secciones dinámicas reordenables/ocultables), Búsqueda Inteligente (sin acentos, multi-token, Levenshtein, historial, categorías, filtros horizontales), Biblioteca ampliada (9 pestañas, 9 criterios de orden asc/desc, duplicados, info técnica), 7 Playlists Inteligentes locales + mosaico 2×2 + portada personalizada + duplicar + M3U8.
- [x] **Fase 4:** Reproductor completo inmersivo (fondo dinámico + desenfoque configurable, artista/álbum tocables, tiempo transcurrido/restante, velocidad, timer, bloqueo táctil, modo conducción), cambio de canciones mediante scroll (`PageView.builder` vertical/horizontal/botones/desactivado + precarga + doble toque favorito + indicación primer uso), Mini reproductor rediseñado (7 estilos + gestos), Cola avanzada (anteriores/actual/próximas, arrastrar, deslizar con deshacer, selección múltiple, guardar como playlist).
- [x] **Fase 5:** Apartado independiente **Personalización** con vista previa en tiempo real (Guardar/Cancelar/Restaurar), 15 temas (AMOLED `#000000`, Dinámico de portada), 11 roles de color, Selector HSV con rueda cromática/HEX/RGB/brillo/saturación/opacidad/recientes/favoritos/paletas, temas con nombre + exportar/importar JSON validado, 13 estilos de visualización de biblioteca configurables por sección y 12 diseños de reproductor (Vinilo y CD giratorios).
- [x] **Fase 6:** Apartado **Premium** (`"Premium · Gratis por ahora"`) administrado por `FeatureAccessService` sin bloqueos ni cobros, Galería interactiva de 18 efectos de Motion Design/Scroll configurables por superficie y Estudio de 8 visualizadores musicales (estilizados reactivos sin micrófono, pausados automáticamente al ocultar/pausar).
- [x] **Fase 7:** Audio avanzado real (`AndroidEqualizer` 12 presets + hardware bands, `AndroidLoudnessEnhancer`, velocidad, tono, crossfade 0–12 s, fade pausa/reanudar, gapless, bucle A–B, temporizador), Letras completas (embebidas, `.lrc`, `.txt`, importar, editar, sincronización táctil + offset + pantalla completa), Estadísticas mejoradas (6 filtros, Top 10, gráfico 24h, historial, compartir PNG, pausar/borrar historial), Idioma ES/EN centralizado y Bienvenida opcional de 6 pasos.
- [x] **Fase 8:** Optimizaciones de rendimiento (`RepaintBoundary`, modo rendimiento/ahorro de batería), suite completa de 39 pruebas unitarias y de widgets, `dart format lib`, `flutter analyze`, y compilación APK Android.

---

## Limitaciones Técnicas Documentadas (sin controles falsos)

- **Ecualizador hardware (`AndroidEqualizer`) y Loudness (`AndroidLoudnessEnhancer`):** Operan con DSP nativo real en Android; en Windows/iOS la UI explica claramente la limitación sin mostrar sliders simulados.
- **Balance estéreo izquierdo/derecho:** No está expuesto de forma nativa por `just_audio` multiplataforma, por lo que no se incluye un control decorativo engañoso.
- **Visualizadores musicales:** Son animaciones reactivas estilizadas al estado de reproducción (no solicitan permiso de micrófono ni capturan PCM de hardware), claramente indicado en la interfaz.
- **Verificación en hardware físico / emulador:** Todas las pruebas ejecutadas corresponden a análisis estático, pruebas unitarias y de widgets en entorno de código + compilación real de APK; las pruebas físicas de pantalla de bloqueo, Bluetooth, desconexión de audífonos y widget de launcher requieren instalación del APK en un dispositivo o emulador Android.
