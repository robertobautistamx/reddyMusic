import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../personalization/providers/personalization_provider.dart';

enum LegalDocumentType { privacyPolicy, termsAndConditions }

class LegalDocumentScreen extends ConsumerWidget {
  const LegalDocumentScreen({super.key, required this.type});

  final LegalDocumentType type;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final strings = ref.watch(appStringsProvider);
    final isEn = strings.isEnglish;

    final isPrivacy = type == LegalDocumentType.privacyPolicy;
    final title = isPrivacy
        ? (isEn ? 'Privacy Policy' : 'Política de privacidad')
        : (isEn ? 'Terms & Conditions' : 'Términos y condiciones');

    final sections = isPrivacy ? _privacySections(isEn) : _termsSections(isEn);

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Icon(
                        isPrivacy
                            ? Icons.privacy_tip_outlined
                            : Icons.description_outlined,
                        color: cs.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Reddy Music',
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              isEn
                                  ? '100% local & offline · Last updated: December 2026'
                                  : '100 % local y sin conexión · Última actualización: diciembre 2026',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final section in sections) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.primary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          section.body,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }

  List<_LegalSection> _privacySections(bool isEn) {
    if (isEn) {
      return const [
        _LegalSection(
          title: '1. Data collection',
          body: 'Reddy Music does not collect, sell, or share personal data with third parties. The app works completely offline and does not require an account or internet connection.',
        ),
        _LegalSection(
          title: '2. Local storage & permissions',
          body: 'Audio storage permission is used exclusively to scan and play music files stored on your device. Notification permission is used only to display playback controls on your notification shade and lock screen.',
        ),
        _LegalSection(
          title: '3. Profile, playlists & statistics',
          body: 'Your profile name, avatar, banner, playlists, favorites, listening history (Reddy Pulse), and visual preferences are stored strictly on your device. You can export or delete them at any time.',
        ),
        _LegalSection(
          title: '4. No ads or tracking',
          body: 'Reddy Music contains no advertising SDKs, no analytics trackers, and no background telemetry.',
        ),
      ];
    }
    return const [
      _LegalSection(
        title: '1. Recopilación de datos',
        body: 'Reddy Music no recopila, vende ni comparte datos personales con terceros. La aplicación funciona completamente sin conexión y no requiere cuenta ni acceso a internet.',
      ),
      _LegalSection(
        title: '2. Almacenamiento local y permisos',
        body: 'El permiso de almacenamiento de audio se utiliza exclusivamente para escanear y reproducir los archivos de música guardados en tu dispositivo. El permiso de notificaciones se usa únicamente para mostrar los controles de reproducción en la barra de notificaciones y la pantalla de bloqueo.',
      ),
      _LegalSection(
        title: '3. Perfil, playlists y estadísticas',
        body: 'Tu nombre de perfil, foto, banner, playlists, favoritos, historial de escucha (Reddy Pulse) y preferencias visuales se guardan únicamente en tu dispositivo. Puedes exportarlos o eliminarlos en cualquier momento.',
      ),
      _LegalSection(
        title: '4. Sin anuncios ni rastreo',
        body: 'Reddy Music no incluye publicidad, rastreadores de analítica ni telemetría en segundo plano.',
      ),
    ];
  }

  List<_LegalSection> _termsSections(bool isEn) {
    if (isEn) {
      return const [
        _LegalSection(
          title: '1. Use of the app',
          body: 'Reddy Music is a local offline audio player designed for playing audio files that you already own or have legal access to on your device.',
        ),
        _LegalSection(
          title: '2. User content & responsibility',
          body: 'You are solely responsible for the audio files, cover artwork, lyrics, and backups you manage with the app. Reddy Music does not provide, host, or distribute copyrighted music.',
        ),
        _LegalSection(
          title: '3. Backups & local data',
          body: 'Because all data is stored locally on your device, we recommend using the built-in backup export feature before uninstalling the app or changing devices.',
        ),
        _LegalSection(
          title: '4. Updates & availability',
          body: 'The app is provided "as is" and may receive improvements or feature updates over time without prior notice.',
        ),
      ];
    }
    return const [
      _LegalSection(
        title: '1. Uso de la aplicación',
        body: 'Reddy Music es un reproductor de audio local sin conexión diseñado para reproducir archivos de música que ya posees o a los que tienes acceso legal en tu dispositivo.',
      ),
      _LegalSection(
        title: '2. Contenido y responsabilidad del usuario',
        body: 'Eres el único responsable de los archivos de audio, portadas, letras y copias de seguridad que gestiones con la aplicación. Reddy Music no ofrece, aloja ni distribuye música con derechos de autor.',
      ),
      _LegalSection(
        title: '3. Copias de seguridad y datos locales',
        body: 'Dado que toda la información se guarda localmente en tu dispositivo, recomendamos usar la función integrada de exportación de respaldo antes de desinstalar la app o cambiar de teléfono.',
      ),
      _LegalSection(
        title: '4. Actualizaciones y disponibilidad',
        body: 'La aplicación se ofrece tal cual y puede recibir mejoras o actualizaciones de funciones con el tiempo sin previo aviso.',
      ),
    ];
  }
}

class _LegalSection {
  const _LegalSection({required this.title, required this.body});

  final String title;
  final String body;
}
