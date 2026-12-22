package com.pradeepapp.log

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class PomodoroTimerActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        if (intent == null) return
        when (intent.action) {
            PomodoroTimerNotificationManager.ACTION_TOGGLE_TIMER -> {
                val (isRunning, remainingSeconds) = PomodoroTimerNotificationManager.toggleState(context)
                val action = if (isRunning) "resume_session" else "pause_session"
                MainActivity.sendTimerActionToFlutter(action, remainingSeconds)
            }
            PomodoroTimerNotificationManager.ACTION_STOP_TIMER -> {
                PomodoroTimerNotificationManager.dismissNotification(context)
                MainActivity.sendTimerActionToFlutter("stop_session", 0)
            }
        }
    }
}
