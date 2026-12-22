package com.pradeepapp.log

import android.app.AppOpsManager
import android.app.usage.UsageStatsManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var homeWidgetChannel: MethodChannel? = null
    private var initialWidgetAction: Map<String, String>? = null
    private var activityReminderChannel: MethodChannel? = null
    private var initialActivityReminderId: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        initialWidgetAction = extractWidgetAction(intent)
        initialActivityReminderId = extractActivityReminderId(intent)
        intent?.removeExtra("activity_reminder_id")

        homeWidgetChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.pradeepapp.log/home_widget"
        ).also { channel ->
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "updatePendingActivity" -> {
                        val id = call.argument<String>("id") ?: ""
                        val name = call.argument<String>("name") ?: ""
                        val symbol = call.argument<String>("symbol") ?: ""
                        val activityTimeLabel = call.argument<String>("activityTimeLabel") ?: ""
                        val pendingCount = call.argument<Int>("pendingCount") ?: 0
                        val nextId = call.argument<String>("nextId") ?: ""
                        val nextName = call.argument<String>("nextName") ?: ""
                        val nextSymbol = call.argument<String>("nextSymbol") ?: ""
                        val nextTimeLabel = call.argument<String>("nextTimeLabel") ?: ""
                        val nextDueAtMs = call.argument<Number>("nextDueAtMs")?.toLong() ?: 0L
                        val upcomingCount = call.argument<Int>("upcomingCount") ?: 0
                        getSharedPreferences(
                            PendingActivityWidgetProvider.PREFS_NAME,
                            Context.MODE_PRIVATE
                        ).edit()
                            .putString(PendingActivityWidgetProvider.KEY_ACTIVITY_ID, id)
                            .putString(PendingActivityWidgetProvider.KEY_ACTIVITY_NAME, name)
                            .putString(PendingActivityWidgetProvider.KEY_ACTIVITY_SYMBOL, symbol)
                            .putString(PendingActivityWidgetProvider.KEY_ACTIVITY_TIME_LABEL, activityTimeLabel)
                            .putInt(PendingActivityWidgetProvider.KEY_PENDING_COUNT, pendingCount)
                            .putString(PendingActivityWidgetProvider.KEY_NEXT_ID, nextId)
                            .putString(PendingActivityWidgetProvider.KEY_NEXT_NAME, nextName)
                            .putString(PendingActivityWidgetProvider.KEY_NEXT_SYMBOL, nextSymbol)
                            .putString(PendingActivityWidgetProvider.KEY_NEXT_TIME_LABEL, nextTimeLabel)
                            .putLong(PendingActivityWidgetProvider.KEY_NEXT_DUE_AT_MS, nextDueAtMs)
                            .putInt(PendingActivityWidgetProvider.KEY_UPCOMING_COUNT, upcomingCount)
                            .apply()
                        PendingActivityWidgetProvider.updateAllWidgets(applicationContext)
                        PendingActivityWidgetProvider.scheduleNextRefresh(applicationContext, nextDueAtMs)
                        result.success(true)
                    }
                    "getInitialWidgetAction" -> {
                        val payload = initialWidgetAction
                        initialWidgetAction = null
                        result.success(payload)
                    }
                    "updateWaterLog" -> {
                        val todayMl = call.argument<Number>("todayMl")?.toInt() ?: 0
                        val dailyGoalMl = call.argument<Number>("dailyGoalMl")?.toInt() ?: 2000
                        getSharedPreferences(
                            WaterLogWidgetProvider.PREFS_NAME,
                            Context.MODE_PRIVATE
                        ).edit()
                            .putInt(WaterLogWidgetProvider.KEY_WATER_TODAY_ML, todayMl)
                            .putInt(WaterLogWidgetProvider.KEY_WATER_GOAL_ML, dailyGoalMl)
                            .putString(WaterLogWidgetProvider.KEY_WATER_DATE, WaterLogWidgetProvider.todayDateKey())
                            .apply()
                        WaterLogWidgetProvider.updateAllWidgets(applicationContext)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.pradeepapp.log/activity_reminder"
        ).also { channel ->
            activityReminderChannel = channel
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "setSchedules" -> {
                        val raw = call.argument<List<Map<String, Any?>>>("schedules") ?: emptyList()
                        val entries = raw.mapNotNull { m ->
                            val id = (m["id"] as? Number)?.toInt() ?: return@mapNotNull null
                            ActivityReminderScheduler.Entry(
                                id = id,
                                title = m["title"] as? String ?: "Activity",
                                subtitle = m["subtitle"] as? String ?: "",
                                triggerAt = (m["triggerAt"] as? Number)?.toLong() ?: 0L,
                                repeatDaily = m["repeatDaily"] as? Boolean ?: false,
                                timeLabel = m["timeLabel"] as? String ?: "",
                                activityId = m["activityId"] as? String ?: ""
                            )
                        }
                        ActivityReminderScheduler.setSchedules(applicationContext, entries)
                        result.success(true)
                    }
                    "cancelAll" -> {
                        ActivityReminderScheduler.cancelAll(applicationContext)
                        result.success(true)
                    }
                    "getInitialActivityReminderId" -> {
                        val id = initialActivityReminderId
                        initialActivityReminderId = null
                        result.success(id)
                    }
                    else -> result.notImplemented()
                }
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.pradeepapp.log/app_usage"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "hasUsagePermission" -> {
                    result.success(hasUsageStatsPermission())
                }
                "openUsageSettings" -> {
                    val settingsIntent = Intent(Settings.ACTION_USAGE_ACCESS_SETTINGS).apply {
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(settingsIntent)
                    result.success(true)
                }
                "getAppUsage" -> {
                    val startMs = call.argument<Number>("startMs")?.toLong()
                        ?: (System.currentTimeMillis() - 86_400_000L)
                    val endMs = call.argument<Number>("endMs")?.toLong()
                        ?: System.currentTimeMillis()
                    result.success(queryAppUsage(startMs, endMs))
                }
                else -> result.notImplemented()
            }
        }

        val timerChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            TIMER_CHANNEL
        )
        timerMethodChannel = timerChannel
        timerChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "showNotification" -> {
                    val title = call.argument<String>("title") ?: "Focus Session"
                    val subtitle = call.argument<String>("subtitle") ?: ""
                    val remainingSeconds = call.argument<Int>("remainingSeconds") ?: 0
                    val isRunning = call.argument<Boolean>("isRunning") ?: true
                    PomodoroTimerNotificationManager.showNotification(
                        applicationContext,
                        title,
                        subtitle,
                        remainingSeconds,
                        isRunning
                    )
                    result.success(true)
                }
                "dismissNotification" -> {
                    PomodoroTimerNotificationManager.dismissNotification(applicationContext)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val reminderId = extractActivityReminderId(intent)
        if (reminderId != null) {
            intent.removeExtra("activity_reminder_id")
            activityReminderChannel?.invokeMethod("onActivityReminderTap", reminderId)
        }
        val payload = extractWidgetAction(intent) ?: return
        homeWidgetChannel?.invokeMethod("onWidgetAction", payload)
    }

    private fun extractActivityReminderId(intent: Intent?): String? {
        val id = intent?.getStringExtra("activity_reminder_id")
        return if (id.isNullOrEmpty()) null else id
    }

    override fun onDestroy() {
        timerMethodChannel = null
        super.onDestroy()
    }

    companion object {
        private const val TIMER_CHANNEL = "com.pradeepapp.log/timer_notification"
        private var timerMethodChannel: MethodChannel? = null

        fun sendTimerActionToFlutter(action: String, remainingSeconds: Int = 0) {
            val data = mapOf(
                "action" to action,
                "remainingSeconds" to remainingSeconds
            )
            timerMethodChannel?.invokeMethod("onTimerAction", data)
        }
    }

    private fun extractWidgetAction(intent: Intent?): Map<String, String>? {
        val action = intent?.getStringExtra(PendingActivityWidgetProvider.EXTRA_WIDGET_ACTION)
            ?: return null
        val activityId = intent.getStringExtra(PendingActivityWidgetProvider.EXTRA_ACTIVITY_ID) ?: ""
        return mapOf(
            "action" to action,
            "activityId" to activityId
        )
    }

    private fun hasUsageStatsPermission(): Boolean {
        val appOps = getSystemService(Context.APP_OPS_SERVICE) as? AppOpsManager ?: return false
        val mode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            appOps.unsafeCheckOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        } else {
            @Suppress("DEPRECATION")
            appOps.checkOpNoThrow(
                AppOpsManager.OPSTR_GET_USAGE_STATS,
                Process.myUid(),
                packageName
            )
        }
        return mode == AppOpsManager.MODE_ALLOWED
    }

    private fun queryAppUsage(startMs: Long, endMs: Long): List<Map<String, Any>> {
        if (!hasUsageStatsPermission()) return emptyList()
        val usageStatsManager =
            getSystemService(Context.USAGE_STATS_SERVICE) as? UsageStatsManager ?: return emptyList()
        val stats = usageStatsManager.queryUsageStats(
            UsageStatsManager.INTERVAL_DAILY,
            startMs,
            endMs
        ) ?: return emptyList()

        val aggregated = mutableMapOf<String, Pair<Long, Long>>()
        for (stat in stats) {
            val pkg = stat.packageName ?: continue
            if (pkg == packageName) continue
            val fgMs = stat.totalTimeInForeground
            if (fgMs < 60_000L) continue
            val existing = aggregated[pkg]
            val newTime = (existing?.first ?: 0L) + fgMs
            val newLastUsed = maxOf(existing?.second ?: 0L, stat.lastTimeUsed)
            aggregated[pkg] = Pair(newTime, newLastUsed)
        }

        val pm = packageManager
        return aggregated.entries
            .sortedByDescending { it.value.first }
            .take(20)
            .map { (pkg, pair) ->
                val appLabel = try {
                    val info = pm.getApplicationInfo(pkg, 0)
                    pm.getApplicationLabel(info).toString()
                } catch (_: PackageManager.NameNotFoundException) {
                    pkg.substringAfterLast('.')
                }
                mapOf(
                    "packageName" to pkg,
                    "appName" to appLabel,
                    "totalMinutes" to (pair.first / 60_000L).toInt(),
                    "lastTimeUsedMs" to pair.second
                )
            }
    }
}
