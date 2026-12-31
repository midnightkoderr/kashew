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

class MonthlyExpenseWidgetProvider : HomeWidgetProvider() {

    // The widget must also refresh at midnight / when the date or time zone changes
    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        val action = intent.action
        if (action == Intent.ACTION_DATE_CHANGED || action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED
        ) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, MonthlyExpenseWidgetProvider::class.java))
            if (ids.isNotEmpty()) onUpdate(context, manager, ids)
        }
    }

    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        // Read the totals from the database so a closed app still shows the current day/month
        val totals = WidgetTotals.load(context, widgetData, income = false, daily = false)
        appWidgetIds.forEach { widgetId ->

            val views = RemoteViews(context.packageName, R.layout.monthly_expense_widget_layout).apply {
                try {
                  // Get the current month as an Arabic numeral
                  val calendar = Calendar.getInstance()
                  val currentMonth = (calendar.get(Calendar.MONTH) + 1).toString() // +1 because months start from 0
                  
                  // Set the correct title directly, not depending on any data that might fail
                  setTextViewText(R.id.monthly_expense_title, context.getString(R.string.widget_month_expense_title, currentMonth.toInt()))

                  setTextViewText(R.id.monthly_expense_amount, WidgetTotals.shown(widgetData, totals?.amount ?: widgetData.getString("monthlyExpenseAmount", null) ?: "0.00"))

                  setTextViewText(R.id.monthly_expense_transactions_number, totals?.count ?: widgetData.getString("monthlyExpenseTransactionsNumber", null) ?: "0 transactions")
                }catch (e: Exception) {
                  // Set default title as fallback
                  setTextViewText(R.id.monthly_expense_title, context.getString(R.string.widget_monthly_expense))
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
                  setInt(R.id.monthly_expense_title, "setTextColor",  android.graphics.Color.parseColor(widgetData.getString("widgetColorText", null)
                  ?: "#FFFFFF"))
                  setInt(R.id.monthly_expense_amount, "setTextColor",  android.graphics.Color.parseColor(widgetData.getString("widgetColorText", null)
                  ?: "#FFFFFF"))
                  setInt(R.id.monthly_expense_transactions_number, "setTextColor",  android.graphics.Color.parseColor(widgetData.getString("widgetColorText", null)
                  ?: "#FFFFFF"))
                }catch (e: Exception){}

                try {
                  val pendingIntentWithData = HomeWidgetLaunchIntent.getActivity(
                          context,
                          MainActivity::class.java,
                          Uri.parse("addTransactionWidget"))
                  setOnClickPendingIntent(R.id.widget_container, pendingIntentWithData)
                }catch (e: Exception){}

            }

            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}
