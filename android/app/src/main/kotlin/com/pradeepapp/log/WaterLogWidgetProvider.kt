package com.pradeepapp.log

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.widget.RemoteViews
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class WaterLogWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        const val PREFS_NAME = "log_home_widget_prefs"
        const val KEY_WATER_TODAY_ML = "water_today_ml"
        const val KEY_WATER_GOAL_ML = "water_goal_ml"
        const val KEY_WATER_DATE = "water_date"

        const val ACTION_OPEN_WATER = "open_water_log"
        const val ACTION_ADD_WATER_250 = "add_water_250"

        fun todayDateKey(): String {
            return SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        }

        fun updateAllWidgets(context: Context) {
            val appWidgetManager = AppWidgetManager.getInstance(context)
            val componentName = ComponentName(context, WaterLogWidgetProvider::class.java)
            val appWidgetIds = appWidgetManager.getAppWidgetIds(componentName)
            for (appWidgetId in appWidgetIds) {
                updateAppWidget(context, appWidgetManager, appWidgetId)
            }
        }

        private fun updateAppWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val savedDate = prefs.getString(KEY_WATER_DATE, "") ?: ""
            val isToday = savedDate == todayDateKey()
            val todayMl = if (isToday) prefs.getInt(KEY_WATER_TODAY_ML, 0) else 0
            val goalMl = prefs.getInt(KEY_WATER_GOAL_ML, 2000).coerceAtLeast(1)

            val percent = ((todayMl * 100.0) / goalMl).toInt().coerceIn(0, 100)

            val views = RemoteViews(context.packageName, R.layout.widget_water_log)
            views.setTextViewText(R.id.water_widget_title, "$todayMl / $goalMl ml")
            val subtitle = if (todayMl >= goalMl) {
                "Goal reached! ($percent%)"
            } else {
                "$percent% of daily goal"
            }
            views.setTextViewText(R.id.water_widget_subtitle, subtitle)
            views.setProgressBar(R.id.water_widget_progress, 100, percent, false)

            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(PendingActivityWidgetProvider.EXTRA_WIDGET_ACTION, ACTION_OPEN_WATER)
            }
            val openPendingIntent = PendingIntent.getActivity(
                context,
                2000 + appWidgetId,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
            )
            views.setOnClickPendingIntent(R.id.water_widget_root, openPendingIntent)

            val addIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                putExtra(PendingActivityWidgetProvider.EXTRA_WIDGET_ACTION, ACTION_ADD_WATER_250)
            }
            val addPendingIntent = PendingIntent.getActivity(
                context,
                3000 + appWidgetId,
                addIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or
                    (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0)
            )
            views.setOnClickPendingIntent(R.id.water_widget_add_btn, addPendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
