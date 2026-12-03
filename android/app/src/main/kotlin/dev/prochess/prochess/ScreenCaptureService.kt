package dev.prochess.prochess

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.SystemClock
import android.util.DisplayMetrics
import android.view.WindowManager
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer

class ScreenCaptureService : Service() {
    private var projection: MediaProjection? = null
    private var reader: ImageReader? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var worker: HandlerThread? = null
    private var handler: Handler? = null
    private var lastFrameAt = 0L
    private var stopped = false

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        createNotificationChannel()
        val notificationBuilder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(this, CHANNEL_ID) else Notification.Builder(this)
        val openApp = PendingIntent.getActivity(this, 0, Intent(this, MainActivity::class.java), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val notification = notificationBuilder
            .setContentTitle("ProChess — obserwowanie szachownicy")
            .setContentText("Ekran jest analizowany lokalnie. Dotknij, aby wrócić do ProChess.")
            .setSmallIcon(android.R.drawable.ic_menu_camera)
            .setContentIntent(openApp)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(NOTIFICATION_ID, notification, android.content.pm.ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }

        try {
            val resultCode = intent.getIntExtra(EXTRA_RESULT_CODE, 0)
            @Suppress("DEPRECATION")
            val resultData = if (Build.VERSION.SDK_INT >= 33) {
                intent.getParcelableExtra(EXTRA_RESULT_DATA, Intent::class.java)
            } else {
                intent.getParcelableExtra(EXTRA_RESULT_DATA)
            }
            if (resultData == null) throw IllegalStateException("Brak zgody na przechwytywanie ekranu")
            val manager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            projection = manager.getMediaProjection(resultCode, resultData)
            startFrameReader()
        } catch (error: Exception) {
            ScreenCaptureBridge.emitError(error.message ?: "Nie można rozpocząć przechwytywania")
            stopSelf()
        }
        return START_NOT_STICKY
    }

    private fun startFrameReader() {
        val metrics = DisplayMetrics()
        @Suppress("DEPRECATION")
        (getSystemService(Context.WINDOW_SERVICE) as WindowManager).defaultDisplay.getRealMetrics(metrics)
        val width = metrics.widthPixels
        val height = metrics.heightPixels
        val density = metrics.densityDpi
        worker = HandlerThread("ProChessScreenFrames").also { it.start() }
        handler = Handler(worker!!.looper)
        reader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
        reader!!.setOnImageAvailableListener({ source ->
            val now = SystemClock.elapsedRealtime()
            if (now - lastFrameAt < FRAME_INTERVAL_MS) {
                source.acquireLatestImage()?.close()
                return@setOnImageAvailableListener
            }
            val image = source.acquireLatestImage() ?: return@setOnImageAvailableListener
            lastFrameAt = now
            try {
                val jpeg = imageToJpeg(image)
                if (jpeg != null) ScreenCaptureBridge.emitFrame(jpeg)
            } catch (error: Exception) {
                ScreenCaptureBridge.emitError(error.message ?: "Błąd odczytu klatki")
            } finally {
                image.close()
            }
        }, handler)
        projection?.registerCallback(object : MediaProjection.Callback() {
            override fun onStop() {
                stopCapture()
            }
        }, handler)
        virtualDisplay = projection?.createVirtualDisplay(
            "ProChessLiveBoard",
            width,
            height,
            density,
            DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
            reader!!.surface,
            null,
            handler
        )
        ScreenCaptureBridge.emitStatus("Przechwytywanie działa")
    }

    private fun imageToJpeg(image: Image): ByteArray? {
        val plane = image.planes.firstOrNull() ?: return null
        val buffer: ByteBuffer = plane.buffer
        val pixelStride = plane.pixelStride
        val rowStride = plane.rowStride
        val rowPadding = rowStride - pixelStride * image.width
        val paddedWidth = image.width + rowPadding / pixelStride
        val padded = Bitmap.createBitmap(paddedWidth, image.height, Bitmap.Config.ARGB_8888)
        buffer.rewind()
        val paddedBytes = ByteArray(rowStride * image.height)
        val available = minOf(buffer.remaining(), paddedBytes.size)
        buffer.get(paddedBytes, 0, available)
        padded.copyPixelsFromBuffer(ByteBuffer.wrap(paddedBytes))
        val bitmap = Bitmap.createBitmap(padded, 0, 0, image.width, image.height)
        padded.recycle()
        val scale = minOf(1.0, MAX_FRAME_WIDTH.toDouble() / bitmap.width)
        val scaled = if (scale < 1.0) {
            Bitmap.createScaledBitmap(bitmap, (bitmap.width * scale).toInt(), (bitmap.height * scale).toInt(), true)
        } else bitmap
        val output = ByteArrayOutputStream()
        scaled.compress(Bitmap.CompressFormat.JPEG, JPEG_QUALITY, output)
        if (scaled !== bitmap) scaled.recycle()
        bitmap.recycle()
        return output.toByteArray()
    }

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(CHANNEL_ID, "ProChess live capture", NotificationManager.IMPORTANCE_LOW)
            (getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).createNotificationChannel(channel)
        }
    }

    private fun stopCapture() {
        if (stopped) return
        stopped = true
        virtualDisplay?.release()
        virtualDisplay = null
        reader?.close()
        reader = null
        projection?.stop()
        projection = null
        worker?.quitSafely()
        worker = null
        handler = null
        ScreenCaptureBridge.emitStatus("Przechwytywanie zatrzymane")
        stopForeground(true)
        stopSelf()
    }

    override fun onDestroy() {
        stopCapture()
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    companion object {
        const val EXTRA_RESULT_CODE = "prochess.resultCode"
        const val EXTRA_RESULT_DATA = "prochess.resultData"
        private const val CHANNEL_ID = "prochess_live_capture"
        private const val NOTIFICATION_ID = 4702
        private const val FRAME_INTERVAL_MS = 1800L
        private const val MAX_FRAME_WIDTH = 1280
        private const val JPEG_QUALITY = 72
    }
}

object ScreenCaptureBridge {
    @Volatile var eventSink: io.flutter.plugin.common.EventChannel.EventSink? = null
    fun emitFrame(bytes: ByteArray) {
        android.os.Handler(android.os.Looper.getMainLooper()).post { eventSink?.success(bytes) }
    }
    fun emitStatus(status: String) {
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            eventSink?.success(mapOf("type" to "status", "message" to status))
        }
    }
    fun emitError(error: String) {
        android.os.Handler(android.os.Looper.getMainLooper()).post {
            eventSink?.success(mapOf("type" to "error", "message" to error))
        }
    }
}
