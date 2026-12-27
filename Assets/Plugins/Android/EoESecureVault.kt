package com.suprastudio.echoesofearth.security

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.io.File
import java.nio.ByteBuffer
import java.security.KeyStore
import java.security.MessageDigest
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * OWASP MASVS-aligned offline-first encrypted save vault for ECHOES OF EARTH.
 * Uses hardware-backed Android Keystore (AES-256-GCM) with atomic writes and .bak recovery.
 */
object EoESecureVault {

    private const val ANDROID_KEYSTORE = "AndroidKeyStore"
    private const val KEY_ALIAS = "com.suprastudio.eoe.savekey.v1"
    private const val TRANSFORMATION = "AES/GCM/NoPadding"
    private const val GCM_TAG_BITS = 128
    private const val IV_LENGTH_BYTES = 12
    private const val HASH_LENGTH_BYTES = 32
    private const val SAVE_DIR_NAME = "eoe_saves"

    private fun getOrCreateKey(): SecretKey {
        val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        val existing = keyStore.getKey(KEY_ALIAS, null) as? SecretKey
        if (existing != null) {
            return existing
        }

        val keyGenerator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        val spec = KeyGenParameterSpec.Builder(
            KEY_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .setRandomizedEncryptionRequired(true)
            .build()

        keyGenerator.init(spec)
        return keyGenerator.generateKey()
    }

    private fun sanitizeSlot(slotName: String): String {
        val clean = slotName.replace(Regex("[^a-zA-Z0-9_-]"), "")
        require(clean.isNotEmpty()) { "Invalid save slot identifier." }
        return clean
    }

    private fun saveDir(context: Context): File {
        val dir = File(context.filesDir, SAVE_DIR_NAME)
        if (!dir.exists()) {
            dir.mkdirs()
        }
        return dir
    }

    @JvmStatic
    fun writeEncryptedSave(context: Context, slotName: String, plainJson: String): Boolean {
        return try {
            val safeSlot = sanitizeSlot(slotName)
            val plaintext = plainJson.toByteArray(Charsets.UTF_8)
            val sha256 = MessageDigest.getInstance("SHA-256").digest(plaintext)

            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.ENCRYPT_MODE, getOrCreateKey())
            val iv = cipher.iv
            val ciphertext = cipher.doFinal(plaintext)

            // Binary format: [12-byte IV][32-byte SHA-256][AES-GCM ciphertext+tag]
            val payload = ByteBuffer.allocate(IV_LENGTH_BYTES + HASH_LENGTH_BYTES + ciphertext.size)
                .put(iv)
                .put(sha256)
                .put(ciphertext)
                .array()

            val dir = saveDir(context)
            val primary = File(dir, "$safeSlot.dat")
            val backup = File(dir, "$safeSlot.bak")
            val temp = File(dir, "$safeSlot.tmp")

            temp.writeBytes(payload)
            if (primary.exists()) {
                primary.copyTo(backup, overwrite = true)
            }
            if (!temp.renameTo(primary)) {
                temp.copyTo(primary, overwrite = true)
                temp.delete()
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    @JvmStatic
    fun readEncryptedSave(context: Context, slotName: String): String {
        val safeSlot = sanitizeSlot(slotName)
        val dir = saveDir(context)
        val primary = File(dir, "$safeSlot.dat")
        val backup = File(dir, "$safeSlot.bak")

        return tryDecryptFile(primary) ?: tryDecryptFile(backup) ?: ""
    }

    private fun tryDecryptFile(file: File): String? {
        if (!file.exists()) return null
        return try {
            val raw = file.readBytes()
            if (raw.size <= IV_LENGTH_BYTES + HASH_LENGTH_BYTES) return null

            val iv = raw.copyOfRange(0, IV_LENGTH_BYTES)
            val expectedHash = raw.copyOfRange(IV_LENGTH_BYTES, IV_LENGTH_BYTES + HASH_LENGTH_BYTES)
            val ciphertext = raw.copyOfRange(IV_LENGTH_BYTES + HASH_LENGTH_BYTES, raw.size)

            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, getOrCreateKey(), GCMParameterSpec(GCM_TAG_BITS, iv))
            val plaintext = cipher.doFinal(ciphertext)

            val actualHash = MessageDigest.getInstance("SHA-256").digest(plaintext)
            if (!MessageDigest.isEqual(expectedHash, actualHash)) {
                return null
            }
            String(plaintext, Charsets.UTF_8)
        } catch (_: Exception) {
            null
        }
    }
}
