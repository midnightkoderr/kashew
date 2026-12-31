package com.kashew

import android.content.Context
import android.content.SharedPreferences
import android.database.sqlite.SQLiteDatabase
import android.util.Log
import org.json.JSONObject
import java.text.NumberFormat
import java.util.Calendar
import java.util.Locale
import kotlin.math.abs
import kotlin.math.floor

/**
 * Computes the monthly / daily expense and income totals for the home screen widgets
 * straight from the app database, so the widgets stay correct while the app is closed
 * (new day, new month) instead of showing whatever the app last wrote.
 *
 * Mirrors the Dart queries in watchTotalWithCountOfWallet:
 *  - only paid transactions in the period
 *  - no balance corrections, loans or transfers
 *  - a refund counts on the expense side (it reduces spending), never as income
 * The app saves the currency conversion and formatting settings to the widget storage
 * every time it runs (see WidgetNativeConfigSync in checkWidgetLaunch.dart).
 */
object WidgetTotals {
    private const val TAG = "KashewWidgetTotals"

    // Matches TransactionSpecialType in tables.dart (stored by index)
    private const val TYPE_CREDIT = 3
    private const val TYPE_DEBT = 4
    private const val TYPE_REFUND = 5

    data class Result(val amount: String, val count: String)

    fun load(context: Context, widgetData: SharedPreferences, income: Boolean, daily: Boolean): Result? {
        val dbFile = AppDatabase.file(context)
        if (!dbFile.exists()) return null

        val cal = Calendar.getInstance()
        cal.set(Calendar.HOUR_OF_DAY, 0); cal.set(Calendar.MINUTE, 0)
        cal.set(Calendar.SECOND, 0); cal.set(Calendar.MILLISECOND, 0)
        if (!daily) cal.set(Calendar.DAY_OF_MONTH, 1)
        val startSeconds = cal.timeInMillis / 1000
        if (daily) cal.add(Calendar.DAY_OF_MONTH, 1) else cal.add(Calendar.MONTH, 1)
        val endSeconds = cal.timeInMillis / 1000 // exclusive

        val side = if (income) {
            "income = 1 AND (type IS NULL OR type != $TYPE_REFUND)"
        } else {
            "(income = 0 OR type = $TYPE_REFUND)"
        }

        val ratios = try {
            JSONObject(widgetData.getString("widgetWalletRatios", null) ?: "{}")
        } catch (e: Exception) {
            JSONObject()
        }

        var db: SQLiteDatabase? = null
        try {
            db = AppDatabase.openReadOnly(dbFile)
            var total = 0.0
            var count = 0
            db.rawQuery(
                "SELECT wallet_fk, SUM(amount), COUNT(*) FROM transactions " +
                    "WHERE paid = 1 AND date_created >= ? AND date_created < ? " +
                    "AND category_fk != '0' AND objective_loan_fk IS NULL " +
                    "AND (type IS NULL OR type NOT IN ($TYPE_CREDIT, $TYPE_DEBT)) " +
                    "AND ($side) GROUP BY wallet_fk",
                arrayOf(startSeconds.toString(), endSeconds.toString()),
            ).use { cursor ->
                while (cursor.moveToNext()) {
                    val ratio = ratios.optDouble(cursor.getString(0) ?: "", 1.0)
                    total += cursor.getDouble(1) * ratio
                    count += cursor.getInt(2)
                }
            }
            return Result(formatAmount(widgetData, abs(total)), formatCount(widgetData, count))
        } catch (e: Exception) {
            Log.e(TAG, "Could not compute widget totals", e)
            return null
        } finally {
            db?.close()
        }
    }

    /** The amount as it may be shown: stars while "Hide amounts" is on, a home screen can be seen by anyone */
    fun shown(widgetData: SharedPreferences, amount: String): String =
        if (widgetData.getString("widgetHideAmounts", null) == "true") {
            (widgetData.getString("widgetCurrencySymbol", null) ?: "") + "****"
        } else {
            amount
        }

    private fun formatAmount(widgetData: SharedPreferences, amount: Double): String {
        val symbol = widgetData.getString("widgetCurrencySymbol", null) ?: ""
        val decimals = widgetData.getString("widgetDecimals", null)?.toIntOrNull() ?: 2
        val custom = widgetData.getString("widgetCustomNumberFormat", null) == "true"
        val locale = if (custom) Locale.US else Locale.getDefault()
        // Same rule as the app: show decimals only when the amount has some
        val rounded = Math.round(amount * Math.pow(10.0, decimals.toDouble())) / Math.pow(10.0, decimals.toDouble())
        val digits = if (rounded != floor(rounded)) decimals else 0
        val formatter = NumberFormat.getNumberInstance(locale)
        formatter.minimumFractionDigits = digits
        formatter.maximumFractionDigits = digits
        val number = formatter.format(rounded)
        return if (custom) number else symbol + number
    }

    private fun formatCount(widgetData: SharedPreferences, count: Int): String {
        val word = if (count == 1) {
            widgetData.getString("widgetTransactionWord", null) ?: "transaction"
        } else {
            widgetData.getString("widgetTransactionsWord", null) ?: "transactions"
        }
        return "$count $word"
    }
}
