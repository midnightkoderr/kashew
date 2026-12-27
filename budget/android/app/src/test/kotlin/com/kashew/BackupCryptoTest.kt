package com.kashew

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class BackupCryptoTest {
    private val data = ByteArray(5000) { it.toByte() }
    private val key = BackupCrypto.createKey("पासवर्ड 123")

    private fun checkRefused(file: ByteArray, password: String?, savedKey: BackupCrypto.Key? = null) {
        assertThrows(BackupCrypto.WrongPasswordException::class.java) {
            BackupCrypto.decrypt(file, password, savedKey)
        }
    }

    @Test
    fun opensWithThePasswordOrTheSavedKey() {
        val file = BackupCrypto.encrypt(data, key)
        assertTrue(BackupCrypto.isEncrypted(file))
        assertArrayEquals(data, BackupCrypto.decrypt(file, "पासवर्ड 123", null))
        assertArrayEquals(data, BackupCrypto.decrypt(file, null, key))
    }

    @Test
    fun oneKeyOpensAllFilesMadeWithIt() {
        val first = BackupCrypto.encrypt(data, key)
        val second = BackupCrypto.encrypt(data.copyOf(10), key)
        val made = BackupCrypto.keyFor(first, "पासवर्ड 123")
        assertTrue(BackupCrypto.isMadeWith(second, made))
        assertArrayEquals(data.copyOf(10), BackupCrypto.decrypt(second, null, made))
        checkRefused(second, null, BackupCrypto.keyFor(second, "other"))
        assertFalse(BackupCrypto.isMadeWith(second, BackupCrypto.createKey("पासवर्ड 123")))
    }

    @Test
    fun refusesAWrongPasswordAndDamagedFiles() {
        val file = BackupCrypto.encrypt(data, key)
        checkRefused(file, "wrong")
        checkRefused(file, null)
        checkRefused(file, null, BackupCrypto.createKey("other"))
        checkRefused(file.copyOf(file.size - 1), null, key)
        checkRefused(file.copyOf(20), null, key)
        checkRefused(file.copyOf().also { it[file.size / 2] = (it[file.size / 2] + 1).toByte() }, null, key)
    }

    @Test
    fun theSameDataNeverLooksTheSame() =
        assertFalse(BackupCrypto.encrypt(data, key).contentEquals(BackupCrypto.encrypt(data, key)))

    @Test
    fun aNormalBackupIsNotEncrypted() =
        assertFalse(BackupCrypto.isEncrypted("SQLite format 3".toByteArray()))

    @Test
    fun matchesTheStandard() {
        // PBKDF2-HMAC-SHA256 test values: "password", "salt", 1 and 4096 iterations
        fun hex(iterations: Int) = BackupCrypto.derive("password", "salt".toByteArray(), iterations)
            .joinToString("") { "%02x".format(it) }
        assertEquals("120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b", hex(1))
        assertEquals("c5e478d59288c841aa530db6845c4c8d962893a001ce4e11a4963873aa98134a", hex(4096))
    }
}
