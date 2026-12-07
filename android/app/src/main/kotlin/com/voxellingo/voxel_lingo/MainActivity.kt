package com.voxellingo.voxel_lingo

import android.content.Intent
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "voxel_lingo/updates")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installedVersion" -> result.success(installedVersion())
                    "updatesDir" -> result.success(File(cacheDir, "updates").path)
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path == null) {
                            result.error("bad_args", "No APK path", null)
                        } else {
                            try {
                                installApk(File(path))
                                result.success(null)
                            } catch (e: Exception) {
                                result.error("install_failed", e.message, null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun installedVersion(): Map<String, Any> {
        val info = packageManager.getPackageInfo(packageName, 0)
        val build = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
        return mapOf("version" to (info.versionName ?: "0.0.0"), "build" to build)
    }

    /// Hands a downloaded APK to Android's own installer, which asks the
    /// person to confirm and checks the signature matches this app.
    private fun installApk(apk: File) {
        // Only APKs the app downloaded into its own cache are installed.
        val updates = File(cacheDir, "updates").canonicalPath
        require(apk.canonicalPath.startsWith(updates + File.separator)) { "Unexpected APK location" }
        require(apk.exists()) { "APK missing" }
        val uri = FileProvider.getUriForFile(this, "$packageName.updates", apk)
        val intent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(intent)
    }
}
