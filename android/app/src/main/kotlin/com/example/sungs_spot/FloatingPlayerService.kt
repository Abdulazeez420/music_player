package com.example.sungs_spot

import android.app.*
import android.content.ComponentName
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.*
import android.support.v4.media.MediaBrowserCompat
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaControllerCompat
import android.support.v4.media.session.PlaybackStateCompat
import android.util.TypedValue
import android.view.*
import android.widget.*
import androidx.core.app.NotificationCompat

/**
 * A foreground service that draws a floating overlay window (SYSTEM_ALERT_WINDOW)
 * so users can control audio playback even after fully closing the app.
 *
 * It connects to audio_service's MediaBrowserService to receive live state
 * updates (title, artist, playing/paused) without any Flutter engine running.
 *
 * Start/stop this service via the MethodChannel `com.example.sungs/floating_player`
 * bridged in MainActivity.
 */
class FloatingPlayerService : Service() {

    companion object {
        const val CHANNEL_ID        = "sungs_spot_floating_channel"
        const val NOTIF_ID          = 7654
        const val EXTRA_TITLE       = "title"
        const val EXTRA_ARTIST      = "artist"
        const val EXTRA_IS_PLAYING  = "isPlaying"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private lateinit var windowManager: WindowManager
    private var floatingView: View? = null
    private var windowParams: WindowManager.LayoutParams? = null

    // Floating view references
    private var titleView:    TextView?    = null
    private var artistView:   TextView?    = null
    private var playPauseBtn: ImageButton? = null

    // Current state (kept in sync by MediaController callbacks)
    private var currentTitle     = "Playing"
    private var currentArtist    = ""
    private var currentIsPlaying = false

    // ── Media browser / controller ────────────────────────────────────────

    private var mediaBrowser:    MediaBrowserCompat?    = null
    private var mediaController: MediaControllerCompat? = null

    private val browserCallback = object : MediaBrowserCompat.ConnectionCallback() {
        override fun onConnected() {
            val token = mediaBrowser?.sessionToken ?: return
            mediaController = MediaControllerCompat(
                this@FloatingPlayerService, token
            ).also { ctrl ->
                ctrl.registerCallback(controllerCallback)
                // Sync UI with whatever state the service is already at
                val playing = ctrl.playbackState?.state.let {
                    it == PlaybackStateCompat.STATE_PLAYING ||
                    it == PlaybackStateCompat.STATE_BUFFERING
                }
                mainHandler.post { syncPlayState(playing) }
                ctrl.metadata?.let { mainHandler.post { syncMetadata(it) } }
            }
        }
        override fun onConnectionFailed() { /* keep last-known state */ }
    }

    private val controllerCallback = object : MediaControllerCompat.Callback() {
        override fun onPlaybackStateChanged(state: PlaybackStateCompat?) {
            val playing = state?.state == PlaybackStateCompat.STATE_PLAYING ||
                          state?.state == PlaybackStateCompat.STATE_BUFFERING
            mainHandler.post { syncPlayState(playing) }
        }
        override fun onMetadataChanged(meta: MediaMetadataCompat?) {
            meta ?: return
            mainHandler.post { syncMetadata(meta) }
        }
    }

    private fun syncPlayState(playing: Boolean) {
        currentIsPlaying = playing
        playPauseBtn?.setImageResource(
            if (playing) android.R.drawable.ic_media_pause
            else         android.R.drawable.ic_media_play
        )
        playPauseBtn?.setColorFilter(Color.parseColor("#1DB954"))
    }

    private fun syncMetadata(meta: MediaMetadataCompat) {
        meta.getString(MediaMetadataCompat.METADATA_KEY_TITLE)?.let {
            currentTitle  = it
            titleView?.text = it
        }
        meta.getString(MediaMetadataCompat.METADATA_KEY_ARTIST)?.let {
            currentArtist  = it
            artistView?.text = it
        }
    }

    // ── Service lifecycle ─────────────────────────────────────────────────

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        createNotificationChannel()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        intent?.getStringExtra(EXTRA_TITLE)?.let        { currentTitle     = it }
        intent?.getStringExtra(EXTRA_ARTIST)?.let       { currentArtist    = it }
        intent?.getBooleanExtra(EXTRA_IS_PLAYING, currentIsPlaying)
               .let { currentIsPlaying = it ?: currentIsPlaying }

        startForeground(NOTIF_ID, buildNotification())

        if (floatingView == null) addFloatingView()
        else                      refreshViewContent()

        if (mediaBrowser?.isConnected != true) connectBrowser()

        return START_STICKY
    }

    override fun onDestroy() {
        mediaController?.unregisterCallback(controllerCallback)
        mediaBrowser?.disconnect()
        floatingView?.let {
            try { windowManager.removeView(it) } catch (_: Exception) {}
        }
        floatingView    = null
        mediaController = null
        mediaBrowser    = null
        super.onDestroy()
    }

    override fun onBind(intent: Intent?) = null

    // ── Build overlay window ──────────────────────────────────────────────

    private fun addFloatingView() {
        val view = buildView()
        floatingView = view

        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O)
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        else
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE

        val displayWidth = resources.displayMetrics.widthPixels
        val params = WindowManager.LayoutParams(
            displayWidth - dp(24),
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT
        ).also {
            it.gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            it.y       = dp(28)
        }
        windowParams = params
        windowManager.addView(view, params)

        // ── Drag ──────────────────────────────────────────────────────────
        var initX = 0; var initY = 0
        var rawX0 = 0f; var rawY0 = 0f
        var isDragging = false

        view.setOnTouchListener { v, event ->
            when (event.action) {
                MotionEvent.ACTION_DOWN -> {
                    initX      = params.x;   initY  = params.y
                    rawX0      = event.rawX; rawY0  = event.rawY
                    isDragging = false
                    false
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - rawX0).toInt()
                    val dy = (event.rawY - rawY0).toInt()
                    if (dx * dx + dy * dy > dp(6) * dp(6)) isDragging = true
                    if (isDragging) {
                        params.x = initX + dx
                        params.y = initY - dy
                        try { windowManager.updateViewLayout(v, params) } catch (_: Exception) {}
                    }
                    isDragging
                }
                else -> isDragging
            }
        }
    }

    private fun buildView(): View {
        // ── Pill container ────────────────────────────────────────────────
        val pill = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity     = Gravity.CENTER_VERTICAL
            setPadding(dp(12), dp(10), dp(8), dp(10))
            background = GradientDrawable().apply {
                shape        = GradientDrawable.RECTANGLE
                cornerRadius = dp(40).toFloat()
                setColor(Color.parseColor("#F0101010"))
                setStroke(dp(1), Color.parseColor("#331DB954"))
            }
            elevation = dp(12).toFloat()
        }

        // ── Green disc ────────────────────────────────────────────────────
        val disc = View(this).apply {
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                colors = intArrayOf(Color.parseColor("#1DB954"), Color.parseColor("#14813C"))
                gradientType = GradientDrawable.RADIAL_GRADIENT
                gradientRadius = dp(16).toFloat()
            }
            setOnClickListener { launchApp() }
        }
        pill.addView(disc, LinearLayout.LayoutParams(dp(32), dp(32)).also {
            it.marginEnd = dp(10)
        })

        // ── Title + Artist ─────────────────────────────────────────────────
        // Tap anywhere on the text area to bring the app to the foreground.
        val textCol = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity     = Gravity.CENTER_VERTICAL
            setOnClickListener { launchApp() }
        }
        titleView = TextView(this).apply {
            text      = currentTitle
            textSize  = 13f
            setTextColor(Color.WHITE)
            maxLines  = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
            typeface  = Typeface.DEFAULT_BOLD
        }
        artistView = TextView(this).apply {
            text      = currentArtist
            textSize  = 10f
            setTextColor(Color.parseColor("#B3B3B3"))
            maxLines  = 1
            ellipsize = android.text.TextUtils.TruncateAt.END
        }
        textCol.addView(titleView)
        textCol.addView(artistView)
        pill.addView(textCol, LinearLayout.LayoutParams(
            0, LinearLayout.LayoutParams.WRAP_CONTENT, 1f
        ).also { it.marginEnd = dp(6) })

        // ── Controls ──────────────────────────────────────────────────────
        val prev = iconBtn(android.R.drawable.ic_media_previous, Color.WHITE) {
            mediaController?.transportControls?.skipToPrevious()
        }
        pill.addView(prev, LinearLayout.LayoutParams(dp(36), dp(36)))

        playPauseBtn = iconBtn(
            if (currentIsPlaying) android.R.drawable.ic_media_pause
            else                  android.R.drawable.ic_media_play,
            Color.parseColor("#1DB954")
        ) {
            if (currentIsPlaying) mediaController?.transportControls?.pause()
            else                  mediaController?.transportControls?.play()
        }
        pill.addView(playPauseBtn, LinearLayout.LayoutParams(dp(42), dp(42)))

        val next = iconBtn(android.R.drawable.ic_media_next, Color.WHITE) {
            mediaController?.transportControls?.skipToNext()
        }
        pill.addView(next, LinearLayout.LayoutParams(dp(36), dp(36)))

        // ── Close ─────────────────────────────────────────────────────────
        val close = iconBtn(
            android.R.drawable.ic_menu_close_clear_cancel,
            Color.parseColor("#888888")
        ) { stopSelf() }
        pill.addView(close, LinearLayout.LayoutParams(dp(30), dp(30)).also {
            it.marginStart = dp(2)
        })

        return pill
    }

    /** Brings the main app activity to the foreground without restarting it. */
    private fun launchApp() {
        val intent = Intent(applicationContext, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT
        }
        startActivity(intent)
    }

    private fun iconBtn(resId: Int, tint: Int, onClick: () -> Unit): ImageButton =
        ImageButton(this).apply {
            setImageResource(resId)
            setBackgroundColor(Color.TRANSPARENT)
            setColorFilter(tint)
            setOnClickListener { onClick() }
        }

    private fun refreshViewContent() {
        titleView?.text  = currentTitle
        artistView?.text = currentArtist
        syncPlayState(currentIsPlaying)
    }

    // ── Media browser ─────────────────────────────────────────────────────

    private fun connectBrowser() {
        val component = ComponentName(
            packageName, "com.ryanheise.audioservice.AudioService"
        )
        mediaBrowser = MediaBrowserCompat(this, component, browserCallback, null)
            .also { it.connect() }
    }

    // ── Notification / channel ────────────────────────────────────────────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            NotificationChannel(
                CHANNEL_ID,
                "Floating Player",
                NotificationManager.IMPORTANCE_LOW
            ).apply { setShowBadge(false) }.also {
                (getSystemService(NOTIFICATION_SERVICE) as NotificationManager)
                    .createNotificationChannel(it)
            }
        }
    }

    private fun buildNotification(): Notification {
        val pi = packageManager.getLaunchIntentForPackage(packageName)?.let { i ->
            PendingIntent.getActivity(
                this, 0, i,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
        }
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setContentTitle(currentTitle)
            .setContentText(if (currentArtist.isNotEmpty()) currentArtist else "Sungs Spot")
            .setSmallIcon(android.R.drawable.ic_media_play)
            .setOngoing(true)
            .setSilent(true)
            .apply { if (pi != null) setContentIntent(pi) }
            .build()
    }

    // ── Helpers ───────────────────────────────────────────────────────────

    private fun dp(value: Int): Int = TypedValue.applyDimension(
        TypedValue.COMPLEX_UNIT_DIP, value.toFloat(), resources.displayMetrics
    ).toInt()
}
