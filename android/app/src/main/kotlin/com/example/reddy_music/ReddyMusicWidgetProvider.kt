package com.example.reddy_music

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.view.KeyEvent
import android.widget.RemoteViews
import java.io.File

class ReddyMusicWidgetProvider : AppWidgetProvider() {
    companion object {
        private const val PREFS_NAME = "reddy_music_widget_prefs"
        private const val KEY_TITLE = "title"
        private const val KEY_ARTIST = "artist"
        private const val KEY_COVER_PATH = "cover_path"
        private const val KEY_IS_PLAYING = "is_playing"
        private const val MAX_COVER_PX = 144

        const val ACTION_PLAY_PAUSE = "com.example.reddy_music.WIDGET_PLAY_PAUSE"
        const val ACTION_NEXT = "com.example.reddy_music.WIDGET_NEXT"
        const val ACTION_PREVIOUS = "com.example.reddy_music.WIDGET_PREVIOUS"

        fun updateWidgetData(
            context: Context,
            title: String,
            artist: String,
            coverPath: String?,
            isPlaying: Boolean
        ) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_TITLE, title)
                .putString(KEY_ARTIST, artist)
                .putString(KEY_COVER_PATH, coverPath ?: "")
                .putBoolean(KEY_IS_PLAYING, isPlaying)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, ReddyMusicWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            if (ids.isNotEmpty()) {
                for (id in ids) {
                    updateSingleWidget(context, manager, id)
                }
            }
        }

        private fun decodeRoundedCover(path: String?): Bitmap? {
            if (path.isNullOrBlank()) return null
            val file = File(path)
            if (!file.exists() || !file.isFile) return null
            return try {
                val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
                BitmapFactory.decodeFile(file.absolutePath, bounds)
                if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

                var sample = 1
                while (bounds.outWidth / sample > MAX_COVER_PX * 2 ||
                    bounds.outHeight / sample > MAX_COVER_PX * 2
                ) {
                    sample *= 2
                }
                val decodeOpts = BitmapFactory.Options().apply { inSampleSize = sample }
                val decoded = BitmapFactory.decodeFile(file.absolutePath, decodeOpts)
                    ?: return null

                val size = minOf(decoded.width, decoded.height)
                val x = (decoded.width - size) / 2
                val y = (decoded.height - size) / 2
                val squared = Bitmap.createBitmap(decoded, x, y, size, size)
                if (squared != decoded) decoded.recycle()

                val scaled = Bitmap.createScaledBitmap(squared, MAX_COVER_PX, MAX_COVER_PX, true)
                if (scaled != squared) squared.recycle()

                val output = Bitmap.createBitmap(MAX_COVER_PX, MAX_COVER_PX, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(output)
                val paint = Paint(Paint.ANTI_ALIAS_FLAG)
                val rect = Rect(0, 0, MAX_COVER_PX, MAX_COVER_PX)
                val rectF = RectF(rect)
                canvas.drawRoundRect(rectF, 22f, 22f, paint)
                paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
                canvas.drawBitmap(scaled, rect, rect, paint)
                scaled.recycle()
                output
            } catch (_: Throwable) {
                null
            }
        }

        private fun updateSingleWidget(
            context: Context,
            manager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val title = prefs.getString(KEY_TITLE, "Reddy Music") ?: "Reddy Music"
            val artist = prefs.getString(KEY_ARTIST, "Toca para abrir") ?: "Toca para abrir"
            val coverPath = prefs.getString(KEY_COVER_PATH, "")
            val isPlaying = prefs.getBoolean(KEY_IS_PLAYING, false)

            val views = RemoteViews(context.packageName, R.layout.reddy_music_widget)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_artist, artist)
            views.setImageViewResource(
                R.id.widget_play_pause,
                if (isPlaying) R.drawable.ic_widget_pause else R.drawable.ic_widget_play
            )

            val coverBitmap = decodeRoundedCover(coverPath)
            if (coverBitmap != null) {
                views.setImageViewBitmap(R.id.widget_cover, coverBitmap)
            } else {
                views.setImageViewResource(R.id.widget_cover, R.drawable.ic_stat_music)
            }

            val launchIntent = Intent(context, MainActivity::class.java)
            val launchPending = PendingIntent.getActivity(
                context,
                0,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, launchPending)
            views.setOnClickPendingIntent(
                R.id.widget_play_pause,
                broadcastPendingIntent(context, ACTION_PLAY_PAUSE, 101)
            )
            views.setOnClickPendingIntent(
                R.id.widget_next,
                broadcastPendingIntent(context, ACTION_NEXT, 102)
            )
            views.setOnClickPendingIntent(
                R.id.widget_prev,
                broadcastPendingIntent(context, ACTION_PREVIOUS, 103)
            )

            manager.updateAppWidget(appWidgetId, views)
        }

        private fun broadcastPendingIntent(
            context: Context,
            action: String,
            requestCode: Int
        ): PendingIntent {
            val intent = Intent(context, ReddyMusicWidgetProvider::class.java).apply {
                this.action = action
            }
            return PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
    }

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val keyCode = when (intent.action) {
            ACTION_PLAY_PAUSE -> KeyEvent.KEYCODE_MEDIA_PLAY_PAUSE
            ACTION_NEXT -> KeyEvent.KEYCODE_MEDIA_NEXT
            ACTION_PREVIOUS -> KeyEvent.KEYCODE_MEDIA_PREVIOUS
            else -> return
        }
        val mediaIntent = Intent(Intent.ACTION_MEDIA_BUTTON).apply {
            setClassName(context.packageName, "com.ryanheise.audioservice.MediaButtonReceiver")
            putExtra(Intent.EXTRA_KEY_EVENT, KeyEvent(KeyEvent.ACTION_DOWN, keyCode))
        }
        context.sendBroadcast(mediaIntent)
    }
}
