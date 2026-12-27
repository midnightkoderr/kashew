package com.kashew

import kotlin.math.max

/** [income] and [title] are null when the message doesn't say */
data class DetectedPayment(
    val amount: Double,
    val currency: String,
    val income: Boolean?,
    val title: String?,
)

/**
 * Finds a payment in the text of a notification. The rules are general on purpose and don't know any
 * bank: they look for an amount with a currency, near a word that says money moved. Banks change
 * their wording often, so don't add rules for a single bank. Mistakes are fine: nothing is saved
 * before the user confirms it.
 *
 * Has no Android imports, so it can be tested on its own (PaymentParserTest).
 */
object PaymentParser {
    private val IGNORE_CASE = RegexOption.IGNORE_CASE

    private const val NUMBER = "\\d+(?:[.,]\\d+)*"
    private const val CURRENCY = "₹|rs|inr|us\\$|\\$|usd|€|eur|£|gbp|¥|cny|jpy|aed"

    // ₹499, Rs.499.00, INR 1,50,000
    private val currencyFirst = Regex("(?<![\\p{L}\\d])($CURRENCY)\\s*[.:]?\\s*($NUMBER)", IGNORE_CASE)

    // 499 INR, 12,50 €, 25元
    private val currencyLast = Regex("(?<![\\p{L}\\d.,])($NUMBER)\\s*($CURRENCY|元)(?![\\p{L}\\d])", IGNORE_CASE)

    // "Avl Bal Rs.", "available limit is INR": what is left, not what was paid
    private val balanceBefore = Regex(
        "\\b(?:bal|balance|avl|avbl|avail|available|limit|lmt|outstanding)\\b[^.;,\\n]{0,40}$", IGNORE_CASE,
    )
    private val balanceAfter = Regex(
        "^\\s*(?:is\\s+)?(?:your\\s+|the\\s+)?(?:current\\s+|available\\s+|avl\\.?\\s+)?(?:bal|balance|limit)\\b",
        IGNORE_CASE,
    )

    private val moneyIn = Regex(
        "\\b(?:credited|received|deposited|refund(?:ed)?|reversed|cr)\\b" +
            "|\\bcredit\\b(?!\\s*(?:card|limit|score))" +
            "|\\b(?:paid|sent)\\s+(?:to\\s+)?you\\b",
        IGNORE_CASE,
    )
    private val moneyOut = Regex(
        "\\b(?:debited|spent|sent|withdrawn|deducted|charged|purchased?|dr)\\b" +
            "|\\bpaid\\b|\\bdebit\\b(?!\\s*card)",
        IGNORE_CASE,
    )

    // Only decide when there is no clearer word
    private val moneyOutWeak = Regex("\\b(?:payment|txn|transaction|transferred|used)\\b", IGNORE_CASE)

    // Nothing was paid (yet)
    private val notPaid = Regex(
        "\\b(?:will|to)\\s+be\\s+(?:auto[- ]?)?(?:debited|deducted|charged|paid|credited)\\b" +
            "|\\b(?:is|are|amount|payment|bill|emi)\\s+(?:over)?due\\b|\\bdue\\s+(?:on|by|date)\\b|\\breminder\\b" +
            "|\\b(?:has|have)\\s+requested\\b|\\brequest(?:s|ing)?\\s+(?:for\\s+|of\\s+)?(?:money|payment|you|₹|rs|inr)" +
            "|\\b(?:failed|declined|unsuccessful|could\\s+not\\s+be|was\\s+not|is\\s+pending)\\b" +
            "|\\botp\\b[^.\\n]{0,40}\\b\\d{4,8}\\b|\\b\\d{4,8}\\b[^.\\n]{0,40}\\b(?:otp|one[- ]time\\s+password)\\b",
        IGNORE_CASE,
    )
    private val advert = Regex(
        "\\b(?:offers?|discount|coupon|voucher|win|eligible|pre-?approved|apply\\s+now|up\\s?to|save|sale|shop\\s+now|flat)\\b|%\\s*off",
        IGNORE_CASE,
    )
    private val surelyPaid = Regex("\\b(?:debited|credited|withdrawn|spent)\\b", IGNORE_CASE)

    private class Amount(val value: Double, val currency: String, val range: IntRange)

    /**
     * Returns null when the text doesn't look like a payment that happened. With [anyAmount] the text is
     * known to be a payment (it matches a template of the user), so only an amount is needed.
     */
    fun parse(text: String, anyAmount: Boolean = false): DetectedPayment? {
        if (!anyAmount) {
            if (notPaid.containsMatchIn(text)) return null
            if (advert.containsMatchIn(text) && !surelyPaid.containsMatchIn(text)) return null
        }
        val amounts = findAmounts(text)
        if (amounts.isEmpty()) return null

        val incoming = moneyIn.findAll(text).map { it.range }.toList()
        // "paid you" is money coming in, not going out
        val outgoing = moneyOut.findAll(text).map { it.range }
            .filter { out -> incoming.none { out.first in it } }.toList()
        val weak = moneyOutWeak.findAll(text).map { it.range }.toList()
        val words = (incoming + outgoing).ifEmpty { weak }
        if (words.isEmpty()) {
            if (!anyAmount) return null
            val first = amounts.first()
            return DetectedPayment(first.value, first.currency, null, null)
        }

        // The amount and the word that are closest to each other belong together
        val (amount, word) = amounts.flatMap { amount -> words.map { amount to it } }
            .minByOrNull { (amount, word) -> distance(amount.range, word) }!!
        val income = word in incoming
        return DetectedPayment(amount.value, amount.currency, income, findTitle(text, income))
    }

    private fun distance(a: IntRange, b: IntRange) = max(0, max(a.first - b.last, b.first - a.last))

    private fun findAmounts(text: String): List<Amount> {
        val found = currencyFirst.findAll(text).map { Triple(it.groupValues[2], it.groupValues[1], it.range) } +
            currencyLast.findAll(text).map { Triple(it.groupValues[1], it.groupValues[2], it.range) }
        return found.mapNotNull { (number, currency, range) ->
            val value = parseNumber(number)
            val isBalance = balanceBefore.containsMatchIn(text.substring(0, range.first)) ||
                balanceAfter.containsMatchIn(text.substring(range.last + 1))
            if (value == null || value <= 0 || isBalance) null else Amount(value, currencyCode(currency), range)
        }.sortedBy { it.range.first }.toList()
    }

    /** 1,50,000.00 and 1.234,56: the last separator is the decimal one, unless it groups thousands */
    fun parseNumber(number: String): Double? {
        val last = number.lastIndexOfAny(charArrayOf('.', ','))
        if (last == -1) return number.toDoubleOrNull()
        val separator = number[last]
        val other = if (separator == '.') ',' else '.'
        val decimals = number.length - last - 1
        val isDecimal = number.count { it == separator } == 1 &&
            (decimals != 3 || other in number || number.startsWith("0"))
        val whole = (if (isDecimal) number.substring(0, last) else number).filter { it.isDigit() }
        return (if (isDecimal) whole + "." + number.substring(last + 1) else whole).toDoubleOrNull()
    }

    private fun currencyCode(text: String) = when (text.lowercase()) {
        "₹", "rs", "inr" -> "inr"
        "$", "us$", "usd" -> "usd"
        "€", "eur" -> "eur"
        "£", "gbp" -> "gbp"
        "¥", "元", "cny" -> "cny"
        else -> text.lowercase()
    }

    // ---- who was paid, or who paid ------------------------------------------------------

    private const val NAME_END =
        "(?=\\s+(?:on|from|via|using|with|ref|refno|upi|thru|through|towards|in|is|has|at|to|by|for|of|dated|avl|your|and)\\b" +
            "|\\s*[.,;:(\\n|]\\s|\\s*[;(\\n|]|\\s+-|\\s+\\d|[.]?\\s*$)"
    private const val NAME = "([\\p{L}\\d][^\\n;|(]{1,39}?)$NAME_END"

    // "Ravi Kumar paid you"
    private const val NAME_START_PAID = "([\\p{L}][\\p{L} .]{1,38}?)\\s+(?:paid|sent)\\s+(?:to\\s+)?you\\b"

    private val paidTo = listOf(
        Regex("\\bat\\s+$NAME", IGNORE_CASE),
        Regex("\\bto\\s+(?:vpa\\s+)?$NAME", IGNORE_CASE),
        Regex("\\b(?:info|vpa|towards)\\b[:\\s]+$NAME", IGNORE_CASE),
        Regex("\\bfor\\s+$NAME", IGNORE_CASE),
    )
    private val paidBy = listOf(
        Regex("\\b(?:from|by)\\s+(?:vpa\\s+)?$NAME", IGNORE_CASE),
        Regex("(?:^|\\n)\\s*$NAME_START_PAID", IGNORE_CASE),
    )

    // An account or a phrase instead of a name
    private val notAName = Regex(
        "^(?:a/?c|acct?|account|your|you|my|the|a|an|card|bank|credit|debit|upi|vpa|x+\\d*|\\*+\\d*|block|call|report|sms|rs|inr|\\d+)\\b|^[\\dx*]+$" +
            "|\\b(?:a/c|acct?|account|card)\\b",
        IGNORE_CASE,
    )

    private fun findTitle(text: String, income: Boolean): String? {
        for (pattern in if (income) paidBy else paidTo) {
            for (match in pattern.findAll(text)) {
                val name = match.groupValues[1].substringBefore('@').trim(' ', '.', ',', '-', ':')
                if (name.length < 2 || notAName.containsMatchIn(name)) continue
                return if (name.any { it.isLowerCase() }) name else capitalizeWords(name)
            }
        }
        return null
    }

    private fun capitalizeWords(name: String) = name.lowercase().split(" ")
        .joinToString(" ") { word -> word.replaceFirstChar { it.uppercase() } }
}
