package com.example.sungs_spot

import android.app.AppOpsManager
import android.app.PictureInPictureParams
import android.content.ContentUris
import android.content.Intent
import android.content.res.Configuration
import android.database.Cursor
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.Settings
import android.util.Base64
import android.util.Rational
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : AudioServiceActivity() {

    private val AUDIO_CHANNEL    = "com.example.music/local_audio"
    private val PIP_CHANNEL       = "com.example.sungs/pip"
    private val FLOATING_CHANNEL  = "com.example.sungs/floating_player"

    private var pipMethodChannel: MethodChannel? = null
    private var isPlayingForPip  = false

    // Last known song metadata — populated by Flutter-side calls
    private var lastTitle    = ""
    private var lastArtist   = ""

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // ── Local audio ───────────────────────────────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, AUDIO_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getLocalSongs" -> result.success(getLocalSongs())
                    "getAlbumArtBytes" -> {
                        val songId = call.argument<Long>("songId")
                        result.success(if (songId != null) getAlbumArtBase64(songId) else null)
                    }
                    else -> result.notImplemented()
                }
            }

        // ── Floating player overlay ───────────────────────────────────────
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, FLOATING_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasOverlayPermission" ->
                        result.success(
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)
                                Settings.canDrawOverlays(this)
                            else true
                        )
                    "isOverlayPermissionRestricted" ->
                        result.success(isOverlayPermissionRestricted())
                    "requestOverlayPermission" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                            // Always open the Manage Overlay Permission page directly.
                            // On sideloaded release builds the toggle may appear grayed out
                            // ("Restricted settings"); the user handles that from the same
                            // screen by tapping the 3-dot menu → "Allow restricted settings".
                            startActivity(Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName")
                            ))
                        }
                        result.success(null)
                    }
                    "showFloatingPlayer" -> {
                        val args = call.arguments as? Map<*, *> ?: emptyMap<Any, Any>()
                        lastTitle  = args["title"]  as? String ?: lastTitle
                        lastArtist = args["artist"] as? String ?: lastArtist
                        val isPlaying = args["isPlaying"] as? Boolean ?: false
                        startFloatingService(lastTitle, lastArtist, isPlaying)
                        result.success(null)
                    }
                    "hideFloatingPlayer" -> {
                        stopService(Intent(this, FloatingPlayerService::class.java))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // ── Picture-in-Picture ────────────────────────────────────────────
        pipMethodChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger, PIP_CHANNEL
        ).also {
            it.setMethodCallHandler { call, result ->
                when (call.method) {
                    "enterPip" -> { enterPipMode(); result.success(null) }
                    "setIsPlaying" -> {
                        isPlayingForPip = call.arguments as? Boolean ?: false
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    // ── PiP lifecycle ─────────────────────────────────────────────────────

    /** Hide floating overlay when app returns to foreground. */
    override fun onResume() {
        super.onResume()
        stopService(Intent(this, FloatingPlayerService::class.java))
    }
    /** Auto-enter PiP when the user presses the Home button while playing. */
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (isPlayingForPip) enterPipMode()
    }

    /** Notify Flutter when the PiP window is entered or exited. */
    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        pipMethodChannel?.invokeMethod("onPipModeChanged", isInPictureInPictureMode)
    }

    private fun startFloatingService(title: String, artist: String, isPlaying: Boolean) {
        val intent = Intent(this, FloatingPlayerService::class.java).apply {
            putExtra(FloatingPlayerService.EXTRA_TITLE,      title)
            putExtra(FloatingPlayerService.EXTRA_ARTIST,     artist)
            putExtra(FloatingPlayerService.EXTRA_IS_PLAYING, isPlaying)
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun enterPipMode() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val params = PictureInPictureParams.Builder()
                .setAspectRatio(Rational(16, 9))
                .build()
            enterPictureInPictureMode(params)
        }
    }

    // ── Local audio impl ──────────────────────────────────────────────────

    private fun getLocalSongs(): List<Map<String, Any?>> {
        val songs = mutableListOf<Map<String, Any?>>()
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI

        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.ALBUM_ID,
        )

        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 " +
                "AND ${MediaStore.Audio.Media.DURATION} >= 30000"

        val cursor: Cursor? = contentResolver.query(
            collection, projection, selection, null,
            "${MediaStore.Audio.Media.TITLE} ASC"
        )

        cursor?.use {
            val idCol       = it.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol    = it.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol   = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol    = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val durationCol = it.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val pathCol     = it.getColumnIndexOrThrow(MediaStore.Audio.Media.DATA)
            val albumIdCol  = it.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)

            while (it.moveToNext()) {
                val id      = it.getLong(idCol)
                val albumId = it.getLong(albumIdCol)
                songs.add(
                    mapOf(
                        "id"            to id.toString(),
                        "title"         to it.getString(titleCol),
                        "artist"        to it.getString(artistCol),
                        "album"         to it.getString(albumCol),
                        "duration"      to it.getLong(durationCol).toString(),
                        "path"          to it.getString(pathCol),
                        "albumArtBase64" to getAlbumArtBase64(albumId),
                    )
                )
            }
        }
        return songs
    }

    private fun getAlbumArtBase64(albumId: Long): String? {
        return try {
            val artUri = ContentUris.withAppendedId(
                Uri.parse("content://media/external/audio/albumart"), albumId
            )
            contentResolver.openInputStream(artUri)?.use { stream ->
                val buffer = ByteArrayOutputStream()
                stream.copyTo(buffer)
                Base64.encodeToString(buffer.toByteArray(), Base64.NO_WRAP)
            }
        } catch (_: Exception) {
            null
        }
    }

    /**
     * Returns true when SYSTEM_ALERT_WINDOW is in the "Restricted settings" blocked state
     * (Android 13+ security feature for sideloaded / ADB-installed apps).
     * In that state the overlay-permission settings page shows "Restricted" and the
     * toggle cannot be tapped; the user must first enable "Allow restricted settings"
     * via Settings → Apps → [app] → ⋮ menu.
     */
    private fun isOverlayPermissionRestricted(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return false
        if (Settings.canDrawOverlays(this)) return false          // already granted
        val appOps = getSystemService(AppOpsManager::class.java) ?: return false
        val mode = appOps.unsafeCheckOpNoThrow(
            AppOpsManager.OPSTR_SYSTEM_ALERT_WINDOW,
            android.os.Process.myUid(),
            packageName
        )
        // MODE_ERRORED (3) is set by the restricted-settings framework when the
        // permission is blocked for sideloaded apps.
        return mode == AppOpsManager.MODE_ERRORED
    }
}
