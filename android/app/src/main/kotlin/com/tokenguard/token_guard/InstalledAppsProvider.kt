package com.tokenguard.token_guard

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.BitmapDrawable
import android.graphics.drawable.Drawable
import android.os.Build
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.ConcurrentHashMap

class InstalledAppsProvider(private val context: Context) {
    private val appContext = context.applicationContext
    private val iconMemoryCache = ConcurrentHashMap<String, ByteArray>()
    private val iconDiskCacheDir = File(appContext.cacheDir, "app_icons").apply {
        if (!exists()) mkdirs()
    }

    suspend fun getLaunchableApps(): List<Map<String, Any?>> = withContext(Dispatchers.IO) {
        val pm = appContext.packageManager
        val intent = Intent(Intent.ACTION_MAIN).apply {
            addCategory(Intent.CATEGORY_LAUNCHER)
        }

        val resolveInfos = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            @Suppress("DEPRECATION")
            pm.queryIntentActivities(intent, 0)
        }

        val seenPackages = HashSet<String>()
        val results = mutableListOf<Map<String, Any?>>()
        val ownPackage = appContext.packageName

        for (info in resolveInfos) {
            val activityInfo = info.activityInfo ?: continue
            val pkg = activityInfo.packageName ?: continue
            if (pkg == ownPackage || !seenPackages.add(pkg)) continue

            val label = info.loadLabel(pm)?.toString()?.trim().orEmpty()
                .ifEmpty { pkg }
            val iconBytes = loadOrCacheIconBytes(pm, pkg, info.loadIcon(pm))

            results.add(
                mapOf(
                    "packageName" to pkg,
                    "appName" to label,
                    "iconBytes" to iconBytes,
                ),
            )
        }

        results.sortBy { (it["appName"] as String).lowercase() }
        results
    }

    private fun loadOrCacheIconBytes(
        pm: PackageManager,
        packageName: String,
        drawable: Drawable?,
    ): ByteArray? {
        iconMemoryCache[packageName]?.let { return it }

        val cacheFile = File(iconDiskCacheDir, "${packageName.replace('/', '_')}.png")
        if (cacheFile.exists() && cacheFile.length() > 0L) {
            return runCatching {
                cacheFile.readBytes().also { iconMemoryCache[packageName] = it }
            }.getOrNull()
        }

        val resolvedDrawable = drawable ?: runCatching {
            pm.getApplicationIcon(packageName)
        }.getOrNull() ?: return null

        val bytes = renderDrawableToPng(resolvedDrawable) ?: return null
        iconMemoryCache[packageName] = bytes
        runCatching { cacheFile.writeBytes(bytes) }
        return bytes
    }

    private fun renderDrawableToPng(drawable: Drawable): ByteArray? {
        val size = 96
        val bitmap = if (drawable is BitmapDrawable && drawable.bitmap != null) {
            val src = drawable.bitmap
            if (src.width == size && src.height == size) {
                src
            } else {
                Bitmap.createScaledBitmap(src, size, size, true)
            }
        } else {
            val created = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(created)
            drawable.setBounds(0, 0, canvas.width, canvas.height)
            drawable.draw(canvas)
            created
        }

        return ByteArrayOutputStream().use { out ->
            bitmap.compress(Bitmap.CompressFormat.PNG, 90, out)
            out.toByteArray()
        }
    }
}
