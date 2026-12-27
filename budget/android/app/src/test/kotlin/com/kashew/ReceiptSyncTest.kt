package com.kashew

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class ReceiptSyncTest {
    private val a = "0b8f-1__1700000000000.jpg"
    private val b = "0b8f-2__1700000000001.jpg"

    private fun plan(
        local: Set<String> = setOf(a, b), backedUp: Set<String> = emptySet(), deleted: Set<String> = emptySet(),
        encrypted: Boolean = false, rewriteAll: Boolean = false,
    ) = ReceiptSync.plan(local, backedUp, deleted, encrypted, rewriteAll)

    @Test
    fun copiesOnlyWhatIsNew() {
        assertEquals(ReceiptSync.Plan(listOf(a, b), emptyList()), plan())
        assertEquals(ReceiptSync.Plan(listOf(b), emptyList()), plan(backedUp = setOf(a)))
        assertEquals(ReceiptSync.Plan(emptyList(), emptyList()), plan(backedUp = setOf(a, b)))
    }

    @Test
    fun keepsPhotosThePhoneDoesNotHave() {
        // Just installed again: the folder is full, the app is empty
        assertEquals(ReceiptSync.Plan(emptyList(), emptyList()), plan(local = emptySet(), backedUp = setOf(a, "$b.enc")))
    }

    @Test
    fun removesDeletedPhotosInBothForms() {
        assertEquals(
            ReceiptSync.Plan(emptyList(), listOf(a, "$b.enc")),
            plan(local = emptySet(), backedUp = setOf(a, "$b.enc", "notes.txt"), deleted = setOf(a, b)),
        )
    }

    @Test
    fun replacesCopiesWhenThePasswordChanges() {
        // Set for the first time: no readable copy may stay behind
        assertEquals(
            ReceiptSync.Plan(listOf(a, b), listOf(a, b)),
            plan(backedUp = setOf(a, b), encrypted = true, rewriteAll = true),
        )
        // Another password
        assertEquals(
            ReceiptSync.Plan(listOf(a, b), emptyList()),
            plan(backedUp = setOf("$a.enc", "$b.enc"), encrypted = true, rewriteAll = true),
        )
        // Taken off
        assertEquals(ReceiptSync.Plan(listOf(a, b), listOf("$a.enc")), plan(backedUp = setOf("$a.enc")))
    }

    @Test
    fun ignoresOtherFiles() {
        assertEquals(a, ReceiptSync.photoName("$a.enc"))
        assertEquals("0b8f-1", ReceiptSync.transactionOf(a))
        for (name in listOf("photo.jpg", "../$a", "x/$a", "$a.part", "a__1.png")) assertNull(ReceiptSync.photoName(name))
    }
}
