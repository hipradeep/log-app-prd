package com.pradeepapp.log

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class ActivityReminderBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        ActivityReminderScheduler.rescheduleAll(context)
    }
}
