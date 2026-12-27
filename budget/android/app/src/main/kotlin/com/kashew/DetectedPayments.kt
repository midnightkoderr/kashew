package com.kashew

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.UUID

/**
 * Payments found in notifications that the user still has to add or dismiss. Kept in the app's
 * private storage as a JSON list, newest first, and shown by detectedPaymentsPage.dart.
 */
object DetectedPayments {
    private const val PREFS = "kashew_detected_payments"
    private const val KEY = "payments"
    private const val MAX_PAYMENTS = 100
    private const val MAX_TEXT_LENGTH = 400

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun asJson(context: Context): String = prefs(context).getString(KEY, null) ?: "[]"

    private fun load(context: Context): List<JSONObject> = try {
        val list = JSONArray(asJson(context))
        (0 until list.length()).map { list.getJSONObject(it) }
    } catch (e: Exception) {
        emptyList()
    }

    private fun save(context: Context, payments: List<JSONObject>) =
        prefs(context).edit().putString(KEY, JSONArray(payments).toString()).apply()

    /** Stores the payment and returns it in the form the app reads (see openDetectedPayment in Dart) */
    @Synchronized
    fun add(context: Context, payment: DetectedPayment, templatePk: String?, app: String, text: String): JSONObject {
        val json = JSONObject().apply {
            put("type", "addTransaction")
            put("id", UUID.randomUUID().toString())
            put("amount", payment.amount.toString())
            put("currency", payment.currency)
            put("date", SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss", Locale.US).format(Date()))
            put("app", app)
            put("text", text.take(MAX_TEXT_LENGTH))
            // Left out when null
            putOpt("income", payment.income)
            putOpt("title", payment.title)
            putOpt("templatePk", templatePk)
        }
        save(context, (listOf(json) + load(context)).take(MAX_PAYMENTS))
        return json
    }

    @Synchronized
    fun remove(context: Context, id: String) =
        save(context, load(context).filter { it.optString("id") != id })

    @Synchronized
    fun clear(context: Context) = save(context, emptyList())
}
