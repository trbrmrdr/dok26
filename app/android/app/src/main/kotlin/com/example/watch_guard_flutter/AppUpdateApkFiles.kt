package com.example.watch_guard_flutter

import android.content.Context
import java.io.File

object AppUpdateApkFiles {
    private const val OTA_UPDATE_DIR = "ota_update"

    fun downloadedFileOrNull(
        context: Context,
        fileName: String,
    ): File? {
        val safeFileName = safeFileNameOrNull(fileName) ?: return null
        return File(context.filesDir, "$OTA_UPDATE_DIR/$safeFileName")
    }

    fun hasDownloadedApk(
        context: Context,
        fileName: String,
    ): Boolean {
        val downloadedFile = downloadedFileOrNull(context, fileName) ?: return false
        return downloadedFile.exists() &&
            downloadedFile.isFile &&
            downloadedFile.length() > 0L
    }

    fun deleteDownloadedApk(
        context: Context,
        fileName: String,
    ): Boolean {
        val downloadedFile = downloadedFileOrNull(context, fileName) ?: return false
        if (!downloadedFile.exists()) {
            return true
        }
        return runCatching { downloadedFile.delete() || !downloadedFile.exists() }
            .getOrDefault(false)
    }

    private fun safeFileNameOrNull(fileName: String): String? {
        val safeFileName = fileName.trim()
        if (safeFileName.isEmpty() ||
            safeFileName.contains("/") ||
            safeFileName.contains("\\") ||
            safeFileName == "." ||
            safeFileName == ".."
        ) {
            return null
        }
        return safeFileName
    }
}
