package com.pradeepapp.log

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ActivityReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null || intent.action != "com.pradeepapp.log.ACTIVITY_REMINDER") return

        // If notifications are blocked, don't re-arm alarms the user cannot see.
        if (!ActivityReminderScheduler.canPostNotifications(context)) return

        val entry = ActivityReminderScheduler.Entry(
            id = intent.getIntExtra("id", 0),
            title = intent.getStringExtra("title") ?: "Activity Reminder",
            subtitle = intent.getStringExtra("subtitle") ?: "",
            triggerAt = intent.getLongExtra("triggerAt", 0L),
            repeatDaily = intent.getBooleanExtra("repeatDaily", false),
            timeLabel = intent.getStringExtra("timeLabel") ?: "",
            activityId = intent.getStringExtra("activityId") ?: "",
            symbol = intent.getStringExtra("symbol") ?: "",
        )

        PomodoroTimerNotificationManager.showActivityReminder(
            context,
            entry.id,
            entry.title,
            entry.subtitle,
            entry.timeLabel,
            entry.activityId,
            entry.symbol,
        )
        ActivityReminderScheduler.onFired(context, entry)
    }
}
