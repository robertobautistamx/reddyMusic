import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/storage_permission_service.dart';
import '../../core/scanner/scanner_provider.dart';
import '../personalization/models/personalization_models.dart';
import '../personalization/providers/personalization_provider.dart';

/// Experiencia de bienvenida corta, moderna y 100 % opcional en 6 pasos:
/// 1. Presentación del reproductor.
/// 2. Explicación clara del acceso local a la música.
/// 3. Solicitud de permisos necesarios (con explicación y reintento si se rechaza).
/// 4. Selección inicial de tema.
/// 5. Escaneo de biblioteca.
/// 6. Explicación breve de los gestos.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.onCompleted});

  final VoidCallback? onCompleted;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _step = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await ref
        .read(personalizationProvider.notifier)
        .modify((c) => c.copyWith(onboardingCompleted: true));
    if (widget.onCompleted != null) {
      widget.onCompleted!();
    } else if (mounted && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _next() {
    if (_step >= 5) {
      _finish();
      return;
    }
    _pageController.nextPage(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final prefs = ref.watch(activePersonalizationProvider);
    final permAsync = ref.watch(audioPermissionProvider);
    final scanProgress = ref.watch(scannerControllerProvider);
    final isAndroid = !kIsWeb && Platform.isAndroid;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text('Paso ${_step + 1} de 6'),
        actions: [TextButton(onPressed: _finish, child: const Text('Omitir'))],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: LinearProgressIndicator(
                    value: (_step + 1) / 6,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (i) => setState(() => _step = i),
                    children: [
                      // 1. Presentación
                      _OnboardingPage(
                        icon: Icons.graphic_eq_rounded,
                        title: 'Bienvenido a Reddy Music',
                        body:
                            'Tu reproductor de música 100 % local, privado y sin anuncios. '
                            'Reproduce MP3, FLAC, M4A, OGG, WAV y Opus con calidad nativa y sin depender de internet.',
                      ),
                      // 2. Explicación del acceso
                      _OnboardingPage(
                        icon: Icons.folder_open_rounded,
                        title: 'Acceso únicamente a tu música',
                        body:
                            'Reddy Music solo lee los archivos de audio en las carpetas que tú elijas. '
                            'Nunca subimos tus canciones ni recopilamos datos personales.',
                      ),
                      // 3. Solicitud de permisos
                      _OnboardingPage(
                        icon: Icons.verified_user_outlined,
                        title: 'Permiso de audio local',
                        body: isAndroid
                            ? 'Necesitamos permiso de acceso a audio para encontrar tus canciones guardadas en el teléfono.'
                            : 'En escritorio no necesitas permisos adicionales: podrás elegir tus carpetas de música directamente.',
                        extra: isAndroid
                            ? permAsync.when(
                                loading: () => const SizedBox.shrink(),
                                error: (_, _) => const SizedBox.shrink(),
                                data: (status) {
                                  if (status ==
                                      StoragePermissionStatus.granted) {
                                    return Chip(
                                      avatar: Icon(
                                        Icons.check_circle_rounded,
                                        color: cs.primary,
                                      ),
                                      label: const Text('Permiso concedido'),
                                    );
                                  }
                                  return Column(
                                    children: [
                                      if (status ==
                                              StoragePermissionStatus.denied ||
                                          status ==
                                              StoragePermissionStatus
                                                  .permanentlyDenied)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 10,
                                          ),
                                          child: Text(
                                            status ==
                                                    StoragePermissionStatus
                                                        .permanentlyDenied
                                                ? 'El permiso fue bloqueado. Ábrelo en Ajustes de Android o inténtalo más tarde.'
                                                : 'Sin este permiso no podremos leer tus archivos de audio. Puedes intentarlo de nuevo o continuar y activarlo después.',
                                            textAlign: TextAlign.center,
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(color: cs.error),
                                          ),
                                        ),
                                      FilledButton.tonalIcon(
                                        onPressed: () {
                                          if (status ==
                                              StoragePermissionStatus
                                                  .permanentlyDenied) {
                                            ref
                                                .read(
                                                  audioPermissionProvider
                                                      .notifier,
                                                )
                                                .openSystemSettings();
                                          } else {
                                            ref
                                                .read(
                                                  audioPermissionProvider
                                                      .notifier,
                                                )
                                                .requestPermission();
                                          }
                                        },
                                        icon: const Icon(
                                          Icons.lock_open_rounded,
                                        ),
                                        label: Text(
                                          status ==
                                                  StoragePermissionStatus
                                                      .permanentlyDenied
                                              ? 'Abrir Ajustes del sistema'
                                              : 'Conceder permiso de música',
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              )
                            : null,
                      ),
                      // 4. Selección inicial de tema
                      _OnboardingPage(
                        icon: Icons.palette_outlined,
                        title: 'Elige tu apariencia inicial',
                        body:
                            'Puedes personalizar 15 temas, colores por componente, diseños de reproductor y animaciones cuando quieras.',
                        extra: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            for (final preset in const [
                              ThemePresetId.elegantDark,
                              ThemePresetId.amoled,
                              ThemePresetId.light,
                              ThemePresetId.oceanBlue,
                              ThemePresetId.emerald,
                              ThemePresetId.dynamicCover,
                            ])
                              ChoiceChip(
                                label: Text(preset.label),
                                selected: prefs.themePreset == preset,
                                onSelected: (_) => ref
                                    .read(personalizationProvider.notifier)
                                    .modify(
                                      (c) => c.copyWith(themePreset: preset),
                                    ),
                              ),
                          ],
                        ),
                      ),
                      // 5. Escaneo de biblioteca
                      _OnboardingPage(
                        icon: Icons.library_music_rounded,
                        title: 'Escanea tu biblioteca',
                        body:
                            'El escaneo se ejecuta en segundo plano para que puedas empezar a escuchar de inmediato.',
                        extra: Column(
                          children: [
                            Wrap(
                              spacing: 10,
                              runSpacing: 10,
                              alignment: WrapAlignment.center,
                              children: [
                                if (isAndroid)
                                  FilledButton.icon(
                                    onPressed: scanProgress.isScanning
                                        ? null
                                        : () => ref
                                              .read(
                                                scannerControllerProvider
                                                    .notifier,
                                              )
                                              .discoverAndScanAndroidMusic(),
                                    icon: const Icon(
                                      Icons.manage_search_rounded,
                                    ),
                                    label: const Text(
                                      'Buscar música en el celular',
                                    ),
                                  ),
                                OutlinedButton.icon(
                                  onPressed: scanProgress.isScanning
                                      ? null
                                      : () => ref
                                            .read(
                                              scannerControllerProvider
                                                  .notifier,
                                            )
                                            .pickAndAddFolder(),
                                  icon: const Icon(
                                    Icons.create_new_folder_outlined,
                                  ),
                                  label: const Text('Elegir carpeta'),
                                ),
                              ],
                            ),
                            if (scanProgress.isScanning) ...[
                              const SizedBox(height: 12),
                              Text(
                                'Escaneando: ${scanProgress.processedFiles}/${scanProgress.totalFiles}',
                              ),
                            ],
                          ],
                        ),
                      ),
                      // 6. Explicación breve de gestos
                      _OnboardingPage(
                        icon: Icons.swipe_vertical_rounded,
                        title: 'Gestos rápidos e intuitivos',
                        body:
                            '• En pantalla completa: desliza arriba o abajo para cambiar de canción.\n'
                            '• Doble toque en la portada: agrega o quita de favoritos.\n'
                            '• En el mini reproductor: desliza hacia arriba para expandir o a los lados para saltar de pista.',
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                  child: Row(
                    children: [
                      if (_step > 0)
                        OutlinedButton(
                          onPressed: () => _pageController.previousPage(
                            duration: const Duration(milliseconds: 240),
                            curve: Curves.easeOutCubic,
                          ),
                          child: const Text('Atrás'),
                        ),
                      const Spacer(),
                      FilledButton(
                        onPressed: _next,
                        child: Text(
                          _step == 5 ? 'Empezar a escuchar' : 'Siguiente',
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingPage extends StatelessWidget {
  const _OnboardingPage({
    required this.icon,
    required this.title,
    required this.body,
    this.extra,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(icon, size: 38, color: cs.onPrimaryContainer),
          ),
          const SizedBox(height: 22),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: cs.onSurfaceVariant,
              height: 1.5,
            ),
          ),
          if (extra != null) ...[const SizedBox(height: 22), extra!],
        ],
      ),
    );
  }
}
