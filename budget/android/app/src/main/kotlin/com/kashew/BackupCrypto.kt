package com.kashew

import java.nio.ByteBuffer
import java.security.GeneralSecurityException
import java.security.SecureRandom
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * Encrypts backups with a password: AES-256-GCM, with a key made from the password by PBKDF2.
 *
 * File: "KASHEWB1", iterations (4 bytes), salt (16), nonce (12), then the encrypted database. The
 * first part is not secret but is checked too, so a changed file is always refused.
 *
 * Has no Android imports, so it can be tested on its own (BackupCryptoTest).
 */
object BackupCrypto {
    private val MAGIC = "KASHEWB1".toByteArray(Charsets.US_ASCII)
    private const val ITERATIONS = 300_000
    private const val MAX_ITERATIONS = 10_000_000 // a damaged file must not keep the phone busy
    private const val SALT_BYTES = 16
    private const val NONCE_BYTES = 12
    private const val TAG_BITS = 128
    private val HEADER_BYTES = MAGIC.size + 4 + SALT_BYTES + NONCE_BYTES

    /** The key made from a password, with what is needed to make it again */
    class Key(val bytes: ByteArray, val salt: ByteArray, val iterations: Int)

    class WrongPasswordException : Exception("Wrong password, or the file is damaged")

    fun isEncrypted(start: ByteArray) =
        start.size >= MAGIC.size && start.copyOf(MAGIC.size).contentEquals(MAGIC)

    fun createKey(password: String): Key {
        val salt = ByteArray(SALT_BYTES).also { SecureRandom().nextBytes(it) }
        return Key(derive(password, salt, ITERATIONS), salt, ITERATIONS)
    }

    fun encrypt(data: ByteArray, key: Key): ByteArray {
        val nonce = ByteArray(NONCE_BYTES).also { SecureRandom().nextBytes(it) }
        val header = ByteBuffer.allocate(HEADER_BYTES)
            .put(MAGIC).putInt(key.iterations).put(key.salt).put(nonce).array()
        return header + cipher(Cipher.ENCRYPT_MODE, key.bytes, nonce, header).doFinal(data)
    }

    /** Uses [savedKey] when the file was made with it, otherwise [password]. Throws WrongPasswordException. */
    fun decrypt(file: ByteArray, password: String?, savedKey: Key?): ByteArray {
        val header = Header(file)
        val key = when {
            password != null -> derive(password, header.salt, header.iterations)
            savedKey != null && header.isFrom(savedKey) -> savedKey.bytes
            else -> throw WrongPasswordException()
        }
        return try {
            cipher(Cipher.DECRYPT_MODE, key, header.nonce, header.bytes).doFinal(file, HEADER_BYTES, file.size - HEADER_BYTES)
        } catch (e: GeneralSecurityException) {
            throw WrongPasswordException()
        }
    }

    /** What is in front of the encrypted data. Throws WrongPasswordException when that is damaged */
    private class Header(file: ByteArray) {
        val bytes: ByteArray
        val iterations: Int
        val salt = ByteArray(SALT_BYTES)
        val nonce = ByteArray(NONCE_BYTES)

        init {
            if (!isEncrypted(file) || file.size < HEADER_BYTES + TAG_BITS / 8) throw WrongPasswordException()
            bytes = file.copyOf(HEADER_BYTES)
            val reader = ByteBuffer.wrap(bytes, MAGIC.size, HEADER_BYTES - MAGIC.size)
            iterations = reader.int
            reader.get(salt)
            reader.get(nonce)
            if (iterations !in 1..MAX_ITERATIONS) throw WrongPasswordException()
        }

        fun isFrom(key: Key) = key.salt.contentEquals(salt) && key.iterations == iterations
    }

    fun isMadeWith(file: ByteArray, key: Key) = Header(file).isFrom(key)

    /** The key for one file, to use again for others that were made with it. Takes about a second */
    fun keyFor(file: ByteArray, password: String): Key {
        val header = Header(file)
        return Key(derive(password, header.salt, header.iterations), header.salt, header.iterations)
    }

    private fun cipher(mode: Int, key: ByteArray, nonce: ByteArray, header: ByteArray) =
        Cipher.getInstance("AES/GCM/NoPadding").apply {
            init(mode, SecretKeySpec(key, "AES"), GCMParameterSpec(TAG_BITS, nonce))
            updateAAD(header)
        }

    /** PBKDF2 with HMAC-SHA256 for one block of 32 bytes. Android only has it built in since version 8 */
    internal fun derive(password: String, salt: ByteArray, iterations: Int): ByteArray {
        require(password.isNotEmpty()) { "The password is empty" }
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(password.toByteArray(Charsets.UTF_8), "HmacSHA256"))
        var block = mac.doFinal(salt + byteArrayOf(0, 0, 0, 1))
        val result = block.copyOf()
        for (i in 1 until iterations) {
            block = mac.doFinal(block)
            for (j in result.indices) result[j] = (result[j].toInt() xor block[j].toInt()).toByte()
        }
        return result
    }
}
