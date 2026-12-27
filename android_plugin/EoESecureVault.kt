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
 * Hardware-backed Android Keystore (AES-256-GCM) native plugin for Godot 4 Android Gradle builds.
 */
object EoESecureVault {
    private const val ANDROID_KEYSTORE = "AndroidKeyStore"
    private const val KEY_ALIAS = "com.suprastudio.eoe.savekey.v1"
    private const val TRANSFORMATION = "AES/GCM/NoPadding"
    private const val GCM_TAG_BITS = 128
    private const val IV_LENGTH_BYTES = 12
    private const val HASH_LENGTH_BYTES = 32

    private fun getOrCreateKey(): SecretKey {
        val keyStore = KeyStore.getInstance(ANDROID_KEYSTORE).apply { load(null) }
        val existing = keyStore.getKey(KEY_ALIAS, null) as? SecretKey
        if (existing != null) return existing
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, ANDROID_KEYSTORE)
        gen.init(
            KeyGenParameterSpec.Builder(KEY_ALIAS, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setRandomizedEncryptionRequired(true)
                .build()
        )
        return gen.generateKey()
    }

    @JvmStatic
    fun writeEncryptedSave(context: Context, slotName: String, plainJson: String): Boolean {
        return try {
            val clean = slotName.replace(Regex("[^a-zA-Z0-9_-]"), "")
            require(clean.isNotEmpty())
            val plaintext = plainJson.toByteArray(Charsets.UTF_8)
            val hash = MessageDigest.getInstance("SHA-256").digest(plaintext)
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.ENCRYPT_MODE, getOrCreateKey())
            val ciphertext = cipher.doFinal(plaintext)
            val payload = ByteBuffer.allocate(IV_LENGTH_BYTES + HASH_LENGTH_BYTES + ciphertext.size)
                .put(cipher.iv).put(hash).put(ciphertext).array()
            val dir = File(context.filesDir, "eoe_saves").apply { mkdirs() }
            val primary = File(dir, "$clean.dat")
            val backup = File(dir, "$clean.bak")
            val temp = File(dir, "$clean.tmp")
            temp.writeBytes(payload)
            if (primary.exists()) primary.copyTo(backup, overwrite = true)
            if (!temp.renameTo(primary)) { temp.copyTo(primary, overwrite = true); temp.delete() }
            true
        } catch (_: Exception) {
            false
        }
    }
}
