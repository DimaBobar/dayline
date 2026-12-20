package com.example.dayline_mobile

import android.appwidget.AppWidgetManager
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.NumberFormat
import java.util.Locale

class DaylineStepsWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: android.content.SharedPreferences
    ) {
        val today = java.text.SimpleDateFormat("yyyy-MM-dd", Locale.US).format(java.util.Date())
        val storedDay = widgetData.getString("dayline_steps_date", "")
        val steps = if (storedDay == today) widgetData.getInt("dayline_steps_today", 0) else 0
        val goal = widgetData.getInt("dayline_steps_goal", 10000).coerceAtLeast(1)
        val formatter = NumberFormat.getIntegerInstance(Locale.getDefault())

        appWidgetIds.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.dayline_steps_widget)
            views.setTextViewText(R.id.dayline_widget_title, "DAYLINE · ШАГИ")
            views.setTextViewText(R.id.dayline_widget_steps, formatter.format(steps))
            views.setTextViewText(R.id.dayline_widget_goal, "из " + formatter.format(goal) + " шагов")
            views.setProgressBar(R.id.dayline_widget_progress, goal, steps.coerceAtMost(goal), false)
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
