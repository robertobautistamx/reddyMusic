package com.example.reddy_music

import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val MEDIA_SCANNER_CHANNEL = "com.reddy.music/android_media_scanner"
        private const val HOME_WIDGET_CHANNEL = "com.reddy.music/home_widget"
        private val SUPPORTED_EXTENSIONS = setOf(
            "mp3", "flac", "m4a", "aac", "ogg", "wav", "opus"
        )
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            HOME_WIDGET_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "updateWidget" -> {
                    val title = call.argument<String>("title") ?: "Reddy Music"
                    val artist = call.argument<String>("artist") ?: "Toca para abrir"
                    val coverPath = call.argument<String>("coverPath")
                    val isPlaying = call.argument<Boolean>("isPlaying") ?: false
                    ReddyMusicWidgetProvider.updateWidgetData(
                        applicationContext,
                        title,
                        artist,
                        coverPath,
                        isPlaying
                    )
                    result.success(null)
                }

                "getLaunchShortcut" -> {
                    result.success(intent?.action)
                }

                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MEDIA_SCANNER_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "queryAudioFiles" -> {
                    val folders = call.argument<List<String>>("folderPaths")
                    try {
                        result.success(queryAudioFilesFromMediaStore(folders))
                    } catch (e: Exception) {
                        result.error("MEDIASTORE_ERROR", e.message, null)
                    }
                }

                "discoverMusicFolders" -> {
                    try {
                        result.success(discoverMusicFoldersFromMediaStore())
                    } catch (e: Exception) {
                        result.error("MEDIASTORE_ERROR", e.message, null)
                    }
                }

                else -> result.notImplemented()
            }
        }
    }

    /**
     * Consulta MediaStore de Android para obtener todas las rutas reales de archivos
     * de audio soportados (filtrados opcionalmente por una lista de carpetas raíz).
     * Esto garantiza compatibilidad total con Scoped Storage en Android 10–16.
     */
    private fun queryAudioFilesFromMediaStore(folderPaths: List<String>?): List<String> {
        val normalizedFolders = folderPaths
            ?.map { it.trimEnd('/', '\\') }
            ?.filter { it.isNotEmpty() }
            ?: emptyList()

        val foundPaths = LinkedHashSet<String>()
        val uri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            MediaStore.Audio.Media.getContentUri(MediaStore.VOLUME_EXTERNAL)
        } else {
            MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        }

        val projection = arrayOf(
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.DISPLAY_NAME
        )

        contentResolver.query(uri, projection, null, null, null)?.use { cursor ->
            val dataColumn = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
            if (dataColumn == -1) return@use

            while (cursor.moveToNext()) {
                val rawPath = cursor.getString(dataColumn) ?: continue
                if (rawPath.isBlank()) continue

                val ext = rawPath.substringAfterLast('.', "").lowercase()
                if (ext !in SUPPORTED_EXTENSIONS) continue

                if (normalizedFolders.isNotEmpty()) {
                    val matchesAnyFolder = normalizedFolders.any { folder ->
                        rawPath.equals(folder, ignoreCase = true) ||
                            rawPath.startsWith("$folder/", ignoreCase = true)
                    }
                    if (!matchesAnyFolder) continue
                }

                val file = File(rawPath)
                if (file.exists() && file.isFile) {
                    foundPaths.add(file.absolutePath)
                }
            }
        }

        return foundPaths.toList()
    }

    /**
     * Detecta automáticamente las carpetas padre donde existe música en el teléfono
     * (por ejemplo `/storage/emulated/0/Music`, `/storage/emulated/0/Download`, etc.).
     */
    private fun discoverMusicFoldersFromMediaStore(): List<String> {
        val files = queryAudioFilesFromMediaStore(null)
        val folders = LinkedHashSet<String>()

        for (filePath in files) {
            val parent = File(filePath).parentFile?.absolutePath ?: continue
            // Ignoramos carpetas ocultas o de sistema (ej. Android/data, Ringtones ocultos).
            if (parent.contains("/Android/data", ignoreCase = true) ||
                parent.contains("/Android/obb", ignoreCase = true) ||
                parent.contains("/.")
            ) {
                continue
            }
            folders.add(parent)
        }

        // Si MediaStore aún no indexa nada, ofrecemos la carpeta estándar Music si existe.
        if (folders.isEmpty()) {
            val defaultMusic =
                Environment.getExternalStoragePublicDirectory(Environment.DIRECTORY_MUSIC)
            if (defaultMusic != null && defaultMusic.exists()) {
                folders.add(defaultMusic.absolutePath)
            }
        }

        return folders.toList()
    }
}
