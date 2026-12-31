package com.kashew

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.GregorianCalendar

class BackupNamesTest {
    private val date = GregorianCalendar(2026, 11, 31, 2, 0, 1).time

    @Test
    fun names() {
        assertEquals("kashew_backup_2026-12-31_02-00-01.sql", BackupNames.create(date, encrypted = false))
        assertEquals("kashew_backup_2026-12-31_02-00-01.enc", BackupNames.create(date, encrypted = true))
    }

    @Test
    fun onlyAutomaticBackupsAreRecognized() {
        assertTrue(BackupNames.isBackup(BackupNames.create(date, encrypted = true)))
        assertTrue(BackupNames.isBackup("kashew-backup-2026-12-30_02-00-01.sql"))
        assertFalse(BackupNames.isBackup("kashew_manual_backup_2026-12-31_02-00-01.enc"))
        assertFalse(BackupNames.isBackup("kashew_backup_notes.txt"))
    }

    @Test
    fun oldAndNewNamesSortByTime() {
        val newestFirst = listOf(
            "kashew-backup-2026-12-30_02-00-01.sql",
            "kashew_backup_2026-12-29_02-00-01.enc",
            "kashew_backup_2026-12-31_02-00-01.enc",
        ).sortedByDescending { BackupNames.timeOf(it) }
        assertEquals(listOf("31", "30", "29"), newestFirst.map { BackupNames.timeOf(it).substring(8, 10) })
    }
}
