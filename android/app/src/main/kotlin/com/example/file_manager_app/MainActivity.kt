package com.MyProMaxFiles

import android.content.Intent
import android.content.pm.PackageManager
import android.database.Cursor
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.os.StatFs
import android.provider.MediaStore
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val CHANNEL = "com.example.file_manager_app/storage"

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
            )
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStorageInfo" -> {
                        try {
                            val extPath = Environment.getExternalStorageDirectory()
                            val extStat = StatFs(extPath.path)
                            val extBlock = extStat.blockSizeLong
                            val extTotal = extStat.blockCountLong * extBlock
                            val extFree = extStat.availableBlocksLong * extBlock

                            result.success(mapOf(
                                "totalBytes" to extTotal.toDouble(),
                                "freeBytes" to extFree.toDouble(),
                                "usedBytes" to (extTotal - extFree).toDouble()
                            ))
                        } catch (e: Exception) {
                            result.error("STORAGE_ERROR", e.message, null)
                        }
                    }
                    "getMediaCounts" -> {
                        try {
                            val imageCount = countImages()
                            val docCount = countDocuments()
                            result.success(mapOf(
                                "imageCount" to imageCount,
                                "docCount" to docCount
                            ))
                        } catch (e: Exception) {
                            result.error("MEDIA_ERROR", e.message, null)
                        }
                    }
                    "isAppInstalled" -> {
                        val pkg = call.argument<String>("package") ?: ""
                        try {
                            packageManager.getPackageInfo(pkg, 0)
                            result.success(true)
                        } catch (_: PackageManager.NameNotFoundException) {
                            result.success(false)
                        }
                    }
                    "launchApp" -> {
                        val pkg = call.argument<String>("package") ?: ""
                        val intent = packageManager.getLaunchIntentForPackage(pkg)
                        if (intent != null) {
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } else {
                            result.success(false)
                        }
                    }
                    "shareFileToMega" -> {
                        val filePath = call.argument<String>("path") ?: ""
                        try {
                            val file = java.io.File(filePath)
                            val uri = androidx.core.content.FileProvider.getUriForFile(
                                this, "${packageName}.fileprovider", file)
                            val mimeType = contentResolver.getType(uri) ?: "*/*"
                            val intent = Intent(Intent.ACTION_SEND).apply {
                                type = mimeType
                                putExtra(Intent.EXTRA_STREAM, uri)
                                setPackage("mega.privacy.android.app")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun countImages(): Int {
        val uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val cursor: Cursor? = contentResolver.query(
            uri,
            arrayOf(MediaStore.Images.Media._ID),
            null, null, null
        )
        val count = cursor?.count ?: 0
        cursor?.close()
        return count
    }

    private fun countDocuments(): Int {
        val uri = MediaStore.Files.getContentUri("external")
        val mimeTypes = arrayOf(
            "application/pdf",
            "application/msword",
            "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
            "application/vnd.ms-excel",
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
            "application/vnd.ms-powerpoint",
            "application/vnd.openxmlformats-officedocument.presentationml.presentation",
            "text/plain"
        )
        val placeholders = mimeTypes.joinToString(" OR ") {
            "${MediaStore.Files.FileColumns.MIME_TYPE} = ?"
        }
        val cursor: Cursor? = contentResolver.query(
            uri,
            arrayOf(MediaStore.Files.FileColumns._ID),
            placeholders,
            mimeTypes,
            null
        )
        val count = cursor?.count ?: 0
        cursor?.close()
        return count
    }
}
