package com.example.frontend

import android.content.Intent
import android.app.AppOpsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.os.Process
import android.provider.Settings
import java.util.concurrent.TimeUnit
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        // A force-stopped app must never resume a previously persisted capture session.
        NativeTeachingAccessibilityService.stopCapture(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CONTROL_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAccessibilityEnabled" -> result.success(NativeTeachingAccessibilityService.isEnabled(this))
                "resolveAppPackage" -> {
                    val query = call.argument<String>("query")?.trim().orEmpty()
                    if (query.isEmpty()) {
                        result.error("empty_query", "Enter an app name", null)
                    } else {
                        val launcherIntent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
                        val matches = packageManager.queryIntentActivities(launcherIntent, 0)
                            .map { it.activityInfo.applicationInfo }
                            .distinctBy { it.packageName }
                            .filter { app ->
                                app.packageName.equals(query, ignoreCase = true) ||
                                    packageManager.getApplicationLabel(app).toString().equals(query, ignoreCase = true)
                            }
                        when (matches.size) {
                            0 -> result.error("app_not_found", "No installed app matches '$query'. Try its full Android package name.", null)
                            1 -> result.success(matches.first().packageName)
                            else -> result.error("app_ambiguous", "More than one installed app is named '$query'. Enter its full package name.", null)
                        }
                    }
                }
                "openAccessibilitySettings" -> {
                    startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS))
                    result.success(true)
                }
                "hasUsageAccess" -> result.success(hasUsageAccess())
                "openUsageAccessSettings" -> {
                    startActivity(Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS))
                    result.success(true)
                }
                "getUsagePatterns" -> {
                    if (!hasUsageAccess()) {
                        result.error("usage_access_required", "Allow TaskMind Usage Access in Android settings first", null)
                    } else {
                        result.success(readWeeklyUsagePatterns())
                    }
                }
                "startCapture" -> {
                    val packageName = call.argument<String>("package")
                    if (packageName.isNullOrBlank()) {
                        result.error("invalid_package", "Enter an Android package name", null)
                    } else {
                        val launch = packageManager.getLaunchIntentForPackage(packageName)
                        if (launch == null) result.error("app_not_found", "No launchable app found for $packageName", null)
                        else {
                            NativeTeachingAccessibilityService.startCapture(this, packageName)
                            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(launch)
                            result.success(true)
                        }
                    }
                }
                "prepareExecution" -> {
                    val packageName = call.argument<String>("package")
                    if (packageName.isNullOrBlank()) {
                        result.error("invalid_package", "Workflow does not specify an Android package", null)
                    } else {
                        val launch = packageManager.getLaunchIntentForPackage(packageName)
                        if (launch == null) result.error("app_not_found", "No launchable app found for $packageName", null)
                        else {
                            NativeTeachingAccessibilityService.prepareExecution(this, packageName)
                            launch.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(launch)
                            result.success(true)
                        }
                    }
                }
                "executeStep" -> {
                    val action = call.argument<String>("action").orEmpty()
                    val target = call.argument<String>("target").orEmpty()
                    val value = call.argument<String>("value")
                    val direction = call.argument<String>("direction")
                    val targetRole = call.argument<String>("targetRole")
                    result.success(NativeTeachingAccessibilityService.executeStep(action, target, value, direction, targetRole))
                }
                "pauseCapture" -> { NativeTeachingAccessibilityService.setCapturing(this, false); result.success(true) }
                "resumeCapture" -> { NativeTeachingAccessibilityService.setCapturing(this, true); result.success(true) }
                "stopCapture" -> { NativeTeachingAccessibilityService.stopCapture(this); result.success(true) }
                else -> result.notImplemented()
            }
        }
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENTS_CHANNEL).setStreamHandler(
            NativeTeachingAccessibilityService.eventStreamHandler
        )
    }

    private fun hasUsageAccess(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as AppOpsManager
        @Suppress("DEPRECATION")
        return appOps.checkOpNoThrow(AppOpsManager.OPSTR_GET_USAGE_STATS, Process.myUid(), packageName) == AppOpsManager.MODE_ALLOWED
    }

    private fun readWeeklyUsagePatterns(): List<Map<String, Any>> {
        val now = System.currentTimeMillis()
        val start = now - TimeUnit.DAYS.toMillis(7)
        val manager = getSystemService(Context.USAGE_STATS_SERVICE) as UsageStatsManager
        val launchablePackages = packageManager.queryIntentActivities(
            Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0
        ).map { it.activityInfo.packageName }.toSet()
        val dailyStats = manager.queryUsageStats(UsageStatsManager.INTERVAL_DAILY, start, now)
        val grouped = dailyStats
            .filter { it.packageName != packageName && it.packageName in launchablePackages && it.totalTimeInForeground >= 60_000L }
            .groupBy { it.packageName }
        return grouped.mapNotNull { (appPackage, entries) ->
            val usedDays = entries.map { it.lastTimeUsed / TimeUnit.DAYS.toMillis(1) }.toSet().size
            if (usedDays < 2) return@mapNotNull null
            val appInfo = try { packageManager.getApplicationInfo(appPackage, 0) } catch (_: Exception) { return@mapNotNull null }
            mapOf(
                "package_name" to appPackage,
                "app_name" to packageManager.getApplicationLabel(appInfo).toString(),
                "days_used" to usedDays,
                "foreground_minutes" to (entries.sumOf { it.totalTimeInForeground } / 60_000L).toInt(),
            )
        }.sortedByDescending { it["days_used"] as Int }.take(30)
    }

    companion object {
        const val CONTROL_CHANNEL = "taskmind/native_teaching"
        const val EVENTS_CHANNEL = "taskmind/native_teaching/events"
    }
}
