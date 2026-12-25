package com.pradeepapp.log

import android.Manifest
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject

/**
 * Schedules activity/subtask reminders with AlarmManager so they can be shown
 * using the app's custom notification layout (flutter_local_notifications
 * cannot render custom RemoteViews).
 */
object ActivityReminderScheduler {
    private const val PREFS = "activity_reminder_prefs"
    private const val KEY = "schedules"
    private const val ACTION = "com.pradeepapp.log.ACTIVITY_REMINDER"
    private const val DAY_MS = 24L * 60L * 60L * 1000L

    data class Entry(
        val id: Int,
        val title: String,
        val subtitle: String,
        val triggerAt: Long,
        val repeatDaily: Boolean,
        val timeLabel: String,
        val activityId: String,
        val symbol: String = "",
    )

    private fun prefs(context: Context) =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun setSchedules(context: Context, entries: List<Entry>) {
        val previousById = load(context).associateBy { it.id }
        val nextById = entries.associateBy { it.id }

        // Cancel alarms that were removed or changed.
        previousById.values.forEach { old ->
            val next = nextById[old.id]
            if (next == null || next != old) {
                cancel(context, old.id)
            }
        }

        // Schedule only new or changed alarms to avoid churn on every sync.
        entries.forEach { entry ->
            val old = previousById[entry.id]
            if (old == null || old != entry) {
                schedule(context, entry)
            }
        }

        save(context, entries)
    }

    fun cancelAll(context: Context) {
        load(context).forEach { cancel(context, it.id) }
        save(context, emptyList())
    }

    fun cancel(context: Context, id: Int) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        alarmManager.cancel(pendingIntent(context, id, null))
    }

    /** Re-registers alarms after a reboot or app update. */
    fun rescheduleAll(context: Context) {
        // Keep persisted entries, but do not re-arm alarms the user cannot see.
        if (!canPostNotifications(context)) return
        val now = System.currentTimeMillis()
        val updated = mutableListOf<Entry>()
        for (entry in load(context)) {
            var current = entry
            if (current.triggerAt <= now) {
                if (!current.repeatDaily) continue
                var t = current.triggerAt
                while (t <= now) t += DAY_MS
                current = current.copy(triggerAt = t)
            }
            schedule(context, current)
            updated.add(current)
        }
        save(context, updated)
    }

    /** Called by the receiver after a reminder fired. */
    fun onFired(context: Context, entry: Entry) {
        if (!entry.repeatDaily) {
            save(context, load(context).filter { it.id != entry.id })
            return
        }
        val now = System.currentTimeMillis()
        var t = entry.triggerAt
        while (t <= now) t += DAY_MS
        val updated = entry.copy(triggerAt = t)
        save(context, load(context).map { if (it.id == entry.id) updated else it })
        schedule(context, updated)
    }

    /** Whether reminders can actually be shown right now. */
    fun canPostNotifications(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(
                context,
                Manifest.permission.POST_NOTIFICATIONS
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return false
        }
        return NotificationManagerCompat.from(context).areNotificationsEnabled()
    }

    private fun schedule(context: Context, entry: Entry) {
        if (!canPostNotifications(context)) return
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val pi = pendingIntent(context, entry.id, entry)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarmManager.canScheduleExactAlarms()) {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                    alarmManager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, entry.triggerAt, pi)
                } else {
                    alarmManager.set(AlarmManager.RTC_WAKEUP, entry.triggerAt, pi)
                }
            } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                alarmManager.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, entry.triggerAt, pi)
            } else {
                alarmManager.setExact(AlarmManager.RTC_WAKEUP, entry.triggerAt, pi)
            }
        } catch (e: SecurityException) {
            alarmManager.set(AlarmManager.RTC_WAKEUP, entry.triggerAt, pi)
        }
    }

    private fun pendingIntent(context: Context, id: Int, entry: Entry?): PendingIntent {
        val intent = Intent(context, ActivityReminderReceiver::class.java).apply {
            action = ACTION
            if (entry != null) {
                putExtra("id", entry.id)
                putExtra("title", entry.title)
                putExtra("subtitle", entry.subtitle)
                putExtra("triggerAt", entry.triggerAt)
                putExtra("repeatDaily", entry.repeatDaily)
                putExtra("timeLabel", entry.timeLabel)
                putExtra("activityId", entry.activityId)
                putExtra("symbol", entry.symbol)
            }
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
        return PendingIntent.getBroadcast(context, id, intent, flags)
    }

    private fun save(context: Context, entries: List<Entry>) {
        val array = JSONArray()
        entries.forEach { entry ->
            array.put(JSONObject().apply {
                put("id", entry.id)
                put("title", entry.title)
                put("subtitle", entry.subtitle)
                put("triggerAt", entry.triggerAt)
                put("repeatDaily", entry.repeatDaily)
                put("timeLabel", entry.timeLabel)
                put("activityId", entry.activityId)
                put("symbol", entry.symbol)
            })
        }
        prefs(context).edit().putString(KEY, array.toString()).apply()
    }

    private fun load(context: Context): List<Entry> {
        val raw = prefs(context).getString(KEY, null) ?: return emptyList()
        return try {
            val array = JSONArray(raw)
            (0 until array.length()).map { i ->
                val obj = array.getJSONObject(i)
                Entry(
                    id = obj.getInt("id"),
                    title = obj.optString("title", "Activity"),
                    subtitle = obj.optString("subtitle", ""),
                    triggerAt = obj.optLong("triggerAt", 0L),
                    repeatDaily = obj.optBoolean("repeatDaily", false),
                    timeLabel = obj.optString("timeLabel", ""),
                    activityId = obj.optString("activityId", ""),
                    symbol = obj.optString("symbol", ""),
                )
            }
        } catch (e: Exception) {
            emptyList()
        }
    }
}
