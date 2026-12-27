package com.kashew

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

// Made-up messages in many styles: the rules must not depend on one bank's wording
class PaymentParserTest {
    private fun check(text: String, amount: Double, income: Boolean?, title: String? = null, currency: String = "inr") =
        assertEquals(text, DetectedPayment(amount, currency, income, title), PaymentParser.parse(text))

    private fun checkNothing(text: String) = assertNull(text, PaymentParser.parse(text))

    @Test
    fun moneyGoingOut() {
        check("Rs.499.00 debited from A/c XX1234 on 05-01-27 to VPA zomato@okbank. Avl Bal Rs.12,345.67", 499.0, false, "zomato")
        check("INR 1,250.50 spent on Card x9876 at AMAZON PAY on 05 Jan. Avl Lmt: INR 98,000", 1250.5, false, "Amazon Pay")
        check("Sent Rs 60 from account *4321 to RAVI KUMAR on 05/01/27. Not you? Call 1800", 60.0, false, "Ravi Kumar")
        check("You paid ₹250 to Ravi Kumar", 250.0, false, "Ravi Kumar")
        check("Your a/c is debited with INR 1,50,000.00. Bal: INR 20,000.00", 150000.0, false)
        check("₹2,000 withdrawn from ATM. Available balance is ₹8,000", 2000.0, false)
        check("Thank you for your payment of Rs.75 at Cafe Blue", 75.0, false, "Cafe Blue")
    }

    @Test
    fun moneyComingIn() {
        check("INR 50,000.00 credited to your A/c XX1234 by ACME LTD. Avl Bal INR 60,000", 50000.0, true, "Acme Ltd")
        check("You received ₹200 from Ravi Kumar", 200.0, true, "Ravi Kumar")
        check("Ravi Kumar paid you ₹120", 120.0, true, "Ravi Kumar")
        check("Google Pay\nAsha sent you ₹150", 150.0, true, "Asha")
        check("Your a/c has credit BY SALARY of Rs 45,000.00. Avl Bal Rs 50,000.00", 45000.0, true, "Salary")
        check("Refund of Rs 349 has been processed", 349.0, true)
    }

    @Test
    fun theBalanceIsNotTheAmount() {
        check("Avl Bal Rs.12,345.67 after Rs.499 was debited from XX1234", 499.0, false)
        checkNothing("Your available balance is INR 12,345.67")
    }

    @Test
    fun otherCurrencies() {
        check("You spent $12.99 at Netflix", 12.99, false, "Netflix", "usd")
        check("Payment of 12,50 € at Cafe Blue", 12.5, false, "Cafe Blue", "eur")
    }

    @Test
    fun nothingWasPaid() {
        checkNothing("Rs.999 will be debited from your account on 10 Jan")
        checkNothing("Your bill of ₹1,200 is due on 5 Jan")
        checkNothing("Payment of ₹500 failed. Any amount debited will be returned")
        checkNothing("Ravi has requested ₹300 from you")
        checkNothing("123456 is your OTP for a purchase of Rs.500")
        checkNothing("Flat ₹200 off! Shop now and save on your next purchase")
        checkNothing("Rate your order of ₹340")
        checkNothing("Your parcel has been sent")
        checkNothing("Meeting at 5")
    }

    @Test
    fun aTemplateOnlyNeedsAnAmount() {
        assertEquals(DetectedPayment(80.0, "inr", null, null), PaymentParser.parse("Meal wallet: ₹80", anyAmount = true))
        assertNull(PaymentParser.parse("Meal wallet", anyAmount = true))
    }

    @Test
    fun numbers() {
        assertEquals(150000.0, PaymentParser.parseNumber("1,50,000.00")!!, 0.0)
        assertEquals(1234.56, PaymentParser.parseNumber("1.234,56")!!, 0.0)
        assertEquals(1234.0, PaymentParser.parseNumber("1,234")!!, 0.0)
        assertEquals(12.5, PaymentParser.parseNumber("12.5")!!, 0.0)
        assertEquals(500.0, PaymentParser.parseNumber("500")!!, 0.0)
    }
}
