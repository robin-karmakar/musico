package com.example.my_music

import android.Manifest
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.util.Size
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

class MainActivity : AudioServiceActivity() {
    private var channel: MethodChannel? = null
    private var pendingText: String? = null
    private var pendingPermission: MethodChannel.Result? = null
    private var pendingSave: MethodChannel.Result? = null
    private var pendingSaveText: String? = null
    private var pendingOpen: MethodChannel.Result? = null
    private val ioExecutor = Executors.newFixedThreadPool(3)
    private val permissionRequestCode = 4711
    private val saveRequestCode = 4721
    private val openRequestCode = 4722

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        val ch = MethodChannel(messenger, "my_music/share")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            if (call.method == "getInitialText") {
                result.success(pendingText)
                pendingText = null
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(messenger, "my_music/app").setMethodCallHandler { call, result ->
            if (call.method == "closeApp") {
                result.success(null)
                finishAndRemoveTask()
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(messenger, "my_music/local").setMethodCallHandler { call, result ->
            when (call.method) {
                "hasPermission" -> result.success(hasAudioPermission())
                "requestPermission" -> requestAudioPermission(result)
                "querySongs" -> ioExecutor.execute {
                    val songs = try {
                        querySongs()
                    } catch (e: Exception) {
                        null
                    }
                    runOnUiThread {
                        if (songs != null) {
                            result.success(songs)
                        } else {
                            result.error("query_failed", "Could not read music from the phone", null)
                        }
                    }
                }
                "getArtwork" -> {
                    val mediaId = (call.argument<Number>("mediaId") ?: 0).toLong()
                    val albumId = (call.argument<Number>("albumId") ?: 0).toLong()
                    val size = (call.argument<Number>("size") ?: 256).toInt()
                    ioExecutor.execute {
                        val bytes = loadArtwork(mediaId, albumId, size)
                        runOnUiThread { result.success(bytes) }
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(messenger, "my_music/backup").setMethodCallHandler { call, result ->
            when (call.method) {
                "saveFile" -> {
                    val name = call.argument<String>("name") ?: "musico_backup.json"
                    pendingSave?.success(false)
                    pendingSave = result
                    pendingSaveText = call.argument<String>("text") ?: ""
                    val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "application/json"
                        putExtra(Intent.EXTRA_TITLE, name)
                    }
                    startActivityForResult(intent, saveRequestCode)
                }
                "openFile" -> {
                    pendingOpen?.success(null)
                    pendingOpen = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                        addCategory(Intent.CATEGORY_OPENABLE)
                        type = "*/*"
                    }
                    startActivityForResult(intent, openRequestCode)
                }
                else -> result.notImplemented()
            }
        }

        extractText(intent)?.let { deliver(it) }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        extractText(intent)?.let { deliver(it) }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            saveRequestCode -> {
                val res = pendingSave
                val text = pendingSaveText
                pendingSave = null
                pendingSaveText = null
                val uri = data?.data
                if (resultCode != RESULT_OK || uri == null || text == null) {
                    res?.success(false)
                    return
                }
                ioExecutor.execute {
                    val ok = try {
                        contentResolver.openOutputStream(uri, "wt")?.use {
                            it.write(text.toByteArray(Charsets.UTF_8))
                        }
                        true
                    } catch (e: Exception) {
                        false
                    }
                    runOnUiThread { res?.success(ok) }
                }
            }
            openRequestCode -> {
                val res = pendingOpen
                pendingOpen = null
                val uri = data?.data
                if (resultCode != RESULT_OK || uri == null) {
                    res?.success(null)
                    return
                }
                ioExecutor.execute {
                    val text = try {
                        contentResolver.openInputStream(uri)?.use {
                            String(it.readBytes(), Charsets.UTF_8)
                        }
                    } catch (e: Exception) {
                        null
                    }
                    runOnUiThread { res?.success(text) }
                }
            }
        }
    }

    private fun audioPermission(): String =
        if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO
        else Manifest.permission.READ_EXTERNAL_STORAGE

    private fun hasAudioPermission(): Boolean =
        ContextCompat.checkSelfPermission(this, audioPermission()) ==
            PackageManager.PERMISSION_GRANTED

    private fun requestAudioPermission(result: MethodChannel.Result) {
        if (hasAudioPermission()) {
            result.success(true)
            return
        }
        pendingPermission?.success(false)
        pendingPermission = result
        ActivityCompat.requestPermissions(this, arrayOf(audioPermission()), permissionRequestCode)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == permissionRequestCode) {
            pendingPermission?.success(
                grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            )
            pendingPermission = null
        }
    }

    private fun querySongs(): List<Map<String, Any?>> {
        val out = ArrayList<Map<String, Any?>>()
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.TRACK
        )
        val selection =
            "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND ${MediaStore.Audio.Media.DURATION} >= 30000"
        val sort = "${MediaStore.Audio.Media.TITLE} COLLATE NOCASE ASC"

        contentResolver.query(collection, projection, selection, null, sort)?.use { c ->
            val idCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
            val titleCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TITLE)
            val artistCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ARTIST)
            val albumCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM)
            val albumIdCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.ALBUM_ID)
            val durCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.DURATION)
            val trackCol = c.getColumnIndexOrThrow(MediaStore.Audio.Media.TRACK)
            while (c.moveToNext()) {
                val id = c.getLong(idCol)
                val m: HashMap<String, Any?> = hashMapOf(
                    "id" to id,
                    "uri" to ContentUris.withAppendedId(collection, id).toString(),
                    "title" to c.getString(titleCol),
                    "artist" to c.getString(artistCol),
                    "album" to c.getString(albumCol),
                    "albumId" to c.getLong(albumIdCol),
                    "durationMs" to c.getLong(durCol),
                    "track" to c.getInt(trackCol)
                )
                out.add(m)
            }
        }
        return out
    }

    private fun loadArtwork(mediaId: Long, albumId: Long, size: Int): ByteArray? {
        return try {
            val bitmap: Bitmap? = if (Build.VERSION.SDK_INT >= 29) {
                val uri = ContentUris.withAppendedId(
                    MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, mediaId
                )
                contentResolver.loadThumbnail(uri, Size(size, size), null)
            } else {
                val uri = ContentUris.withAppendedId(
                    Uri.parse("content://media/external/audio/albumart"), albumId
                )
                contentResolver.openInputStream(uri)?.use { BitmapFactory.decodeStream(it) }
            }
            bitmap?.let { b ->
                val out = ByteArrayOutputStream()
                b.compress(Bitmap.CompressFormat.JPEG, 85, out)
                out.toByteArray()
            }
        } catch (e: Exception) {
            null
        }
    }

    private fun deliver(text: String) {
        pendingText = text
        val ch = channel ?: return
        ch.invokeMethod("onShared", text, object : MethodChannel.Result {
            override fun success(result: Any?) {
                pendingText = null
            }

            override fun error(code: String, message: String?, details: Any?) {}

            override fun notImplemented() {}
        })
    }

    private fun extractText(intent: Intent?): String? {
        if (intent == null) return null
        if (intent.getBooleanExtra("mm_handled", false)) return null
        val text = when (intent.action) {
            Intent.ACTION_SEND -> intent.getStringExtra(Intent.EXTRA_TEXT)
            Intent.ACTION_VIEW -> intent.dataString
            else -> null
        }
        if (text != null) intent.putExtra("mm_handled", true)
        return text
    }
}