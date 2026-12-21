package com.example.dayline_mobile

import android.appwidget.AppWidgetManager
import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.NumberFormat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class DaylineStepsWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: android.content.SharedPreferences
    ) {
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val storedDay = widgetData.getString("dayline_steps_date", "")
        val savedSteps = if (storedDay == today) widgetData.getInt("dayline_steps_today", 0) else 0
        val goal = widgetData.getInt("dayline_steps_goal", 10000).coerceAtLeast(1)
        render(context, appWidgetManager, appWidgetIds, savedSteps, goal)

        // TYPE_STEP_COUNTER is cumulative since reboot. A saved same-day baseline lets the
        // widget refresh its snapshot without needing the Flutter UI to stay open.
        val manager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        val sensor = manager.getDefaultSensor(Sensor.TYPE_STEP_COUNTER) ?: return
        val baselineDay = widgetData.getString("dayline_sensor_baseline_day", "")
        val baseline = widgetData.getInt("dayline_sensor_baseline", -1)
        val baselineSteps = widgetData.getInt("dayline_sensor_base_steps", 0)
        val needsNewBaseline = baselineDay != today || baseline < 0

        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                val total = event.values.firstOrNull()?.toInt() ?: return
                val current = if (widgetData.getString("dayline_steps_date", "") == today) {
                    widgetData.getInt("dayline_steps_today", 0)
                } else 0
                val currentBaseline = widgetData.getInt("dayline_sensor_baseline", total)
                val resetBaseline = needsNewBaseline || total < currentBaseline
                val safeBaseline = if (resetBaseline) total else currentBaseline
                val safeBaseSteps = if (resetBaseline) current else widgetData.getInt("dayline_sensor_base_steps", baselineSteps)
                val sensorSteps = (safeBaseSteps + total - safeBaseline).coerceAtLeast(0)
                val combined = maxOf(current, sensorSteps)
                widgetData.edit()
                    .putString("dayline_steps_date", today)
                    .putInt("dayline_steps_today", combined)
                    .putInt("dayline_sensor_baseline", safeBaseline)
                    .putInt("dayline_sensor_base_steps", safeBaseSteps)
                    .putString("dayline_sensor_baseline_day", today)
                    .putString("dayline_steps_updated", Date().toString())
                    .apply()
                render(context, appWidgetManager, appWidgetIds, combined, goal)
                manager.unregisterListener(this)
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit
        }
        try {
            manager.registerListener(listener, sensor, SensorManager.SENSOR_DELAY_NORMAL)
        } catch (_: SecurityException) {
            // The widget still displays the last saved count until activity permission is granted.
        }
    }

    private fun render(
        context: Context,
        manager: AppWidgetManager,
        ids: IntArray,
        steps: Int,
        goal: Int
    ) {
        val formatter = NumberFormat.getIntegerInstance(Locale.getDefault())
        ids.forEach { id ->
            val views = RemoteViews(context.packageName, R.layout.dayline_steps_widget)
            views.setTextViewText(R.id.dayline_widget_title, "DAYLINE · ШАГИ")
            views.setTextViewText(R.id.dayline_widget_steps, formatter.format(steps))
            views.setTextViewText(R.id.dayline_widget_goal, "из " + formatter.format(goal) + " шагов")
            views.setProgressBar(R.id.dayline_widget_progress, goal, steps.coerceAtMost(goal), false)
            manager.updateAppWidget(id, views)
        }
    }
}
