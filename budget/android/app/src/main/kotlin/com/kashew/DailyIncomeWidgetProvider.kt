package com.kashew

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.Intent
import android.content.ComponentName
import android.content.SharedPreferences
import android.net.Uri
import android.view.View
import android.widget.RemoteViews
import java.util.Calendar
import com.kashew.MainActivity
import es.antonborri.home_widget.HomeWidgetBackgroundIntent
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

class DailyIncomeWidgetProvider : HomeWidgetProvider() {

    // The widget must also refresh at midnight / when the date or time zone changes
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action
        if (action == Intent.ACTION_DATE_CHANGED || action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED
        ) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, DailyIncomeWidgetProvider::class.java))
            if (ids.isNotEmpty()) onUpdate(context, manager, ids)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        // Read the totals from the database so a closed app still shows the current day/month
        val totals = WidgetTotals.load(context, widgetData, income = true, daily = true)
        appWidgetIds.forEach { widgetId ->

            val views = RemoteViews(context.packageName, R.layout.daily_income_widget_layout).apply {
                try {
                  // Set title to context.getString(R.string.widget_daily_income)
                  setTextViewText(R.id.daily_income_title, context.getString(R.string.widget_daily_income))

                  setTextViewText(R.id.daily_income_amount, WidgetTotals.shown(widgetData, totals?.amount ?: widgetData.getString("dailyIncomeAmount", null) ?: "0.00"))

                  setTextViewText(R.id.daily_income_transactions_number, totals?.count ?: widgetData.getString("dailyIncomeTransactionsNumber", null) ?: "0 transactions")
                }catch (e: Exception) {
                  // Set default title as fallback
                  setTextViewText(R.id.daily_income_title, context.getString(R.string.widget_daily_income))
                }

                try {
                  setInt(R.id.widget_background, "setColorFilter",  android.graphics.Color.parseColor(widgetData.getString("widgetColorBackground", null)
                  ?: "#FFFFFF"));
                }catch (e: Exception){}

                try {
                  val alpha = Integer.parseInt(widgetData.getString("widgetAlpha", null)?: "255")
                  setInt(R.id.widget_background, "setImageAlpha",  alpha);
                }catch (e: Exception){}

                try {
                  setInt(R.id.daily_income_title, "setTextColor",  android.graphics.Color.parseColor(widgetData.getString("widgetColorText", null)
                  ?: "#FFFFFF"))
                  setInt(R.id.daily_income_amount, "setTextColor",  android.graphics.Color.parseColor(widgetData.getString("widgetColorText", null)
                  ?: "#FFFFFF"))
                  setInt(R.id.daily_income_transactions_number, "setTextColor",  android.graphics.Color.parseColor(widgetData.getString("widgetColorText", null)
                  ?: "#FFFFFF"))
                }catch (e: Exception){}

                try {
                  val pendingIntentWithData = HomeWidgetLaunchIntent.getActivity(
                          context,
                          MainActivity::class.java,
                          Uri.parse("addTransactionIncomeWidget"))
                  setOnClickPendingIntent(R.id.widget_container, pendingIntentWithData)
                }catch (e: Exception){}

            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
