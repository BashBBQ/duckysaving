package io.github.bashbbq.duckysaving

import android.annotation.TargetApi
import android.app.Activity
import android.content.Context
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.hardware.fingerprint.FingerprintManager
import android.os.Build
import android.os.CancellationSignal
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Chiavi dei budget protetti dietro l'impronta (DECISIONI.md, voce 82).
 *
 * La chiave di ogni budget si cifra (AES-256-GCM) con una chiave del Keystore
 * che si può usare solo dopo un'impronta riconosciuta, una volta per
 * impronta: la finestra di sistema sblocca proprio quel [Cipher], non
 * risponde solo "sì". Se le impronte del telefono cambiano, il Keystore
 * butta la chiave. Serve Android 9 (API 28); prima non è disponibile.
 */
class SbloccoImpronta(private val activity: Activity) : MethodChannel.MethodCallHandler {
    // Fuori dal backup automatico, come tutte le "sharedpref"
    // (backup_rules.xml).
    private val archivio =
        activity.getSharedPreferences("impronta", Context.MODE_PRIVATE)

    /** Una finestra alla volta. */
    private var inCorso = false

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "disponibile") {
            result.success(disponibile())
            return
        }
        val id = call.argument<String>("id")
        if (id == null) {
            result.error("errore", "Manca l'id del budget", null)
            return
        }
        when (call.method) {
            "attiva" -> result.success(archivio.contains(id) && disponibile())
            "togli" -> {
                togli(id)
                result.success(null)
            }
            "salva", "leggi" -> {
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P || !disponibile()) {
                    result.error("errore", "Impronta non disponibile", null)
                } else if (inCorso) {
                    result.error("annullata", null, null)
                } else if (call.method == "salva") {
                    salva(id, call, result)
                } else {
                    leggi(id, call, result)
                }
            }
            else -> result.notImplemented()
        }
    }

    @Suppress("DEPRECATION")
    private fun disponibile(): Boolean = when {
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
            activity.getSystemService(BiometricManager::class.java)
                ?.canAuthenticate(BiometricManager.Authenticators.BIOMETRIC_STRONG) ==
                BiometricManager.BIOMETRIC_SUCCESS
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.P ->
            activity.getSystemService(FingerprintManager::class.java)
                ?.let { it.isHardwareDetected && it.hasEnrolledFingerprints() } == true
        else -> false
    }

    /** Tipo e causa dell'errore: il Keystore spesso non dà un messaggio. */
    private fun descrivi(e: Exception): String =
        generateSequence<Throwable>(e) { it.cause }
            .joinToString(" / ") { "${it.javaClass.simpleName}: ${it.message ?: "-"}" }

    private fun alias(id: String) = "impronta.$id"

    private fun keystore(): KeyStore =
        KeyStore.getInstance("AndroidKeyStore").apply { load(null) }

    private fun togli(id: String) {
        archivio.edit().remove(id).apply()
        try {
            keystore().deleteEntry(alias(id))
        } catch (_: Exception) {
            // Senza il file cifrato la chiave rimasta non serve a niente.
        }
    }

    @TargetApi(Build.VERSION_CODES.P)
    private fun salva(id: String, call: MethodCall, result: MethodChannel.Result) {
        val segreto = call.argument<ByteArray>("chiave")
        if (segreto == null) {
            result.error("errore", "Manca la chiave", null)
            return
        }
        val cipher = try {
            togli(id)
            Cipher.getInstance(TRASFORMAZIONE).apply {
                init(Cipher.ENCRYPT_MODE, nuovaChiave(id))
            }
        } catch (e: Exception) {
            togli(id)
            result.error("errore", descrivi(e), null)
            return
        }
        chiedi(call, cipher, result, seNonRiesce = { togli(id) }) { sbloccato ->
            sbloccato.updateAAD(id.toByteArray())
            val cifrato = sbloccato.iv + sbloccato.doFinal(segreto)
            archivio.edit()
                .putString(id, Base64.encodeToString(cifrato, Base64.NO_WRAP))
                .apply()
            ByteArray(0)
        }
    }

    @TargetApi(Build.VERSION_CODES.P)
    private fun leggi(id: String, call: MethodCall, result: MethodChannel.Result) {
        val cifrato: ByteArray
        val cipher: Cipher
        try {
            val testo = archivio.getString(id, null)
            val chiave = keystore().getKey(alias(id), null) as SecretKey?
            if (testo == null || chiave == null) {
                togli(id)
                result.error("nonValida", null, null)
                return
            }
            cifrato = Base64.decode(testo, Base64.NO_WRAP)
            cipher = Cipher.getInstance(TRASFORMAZIONE).apply {
                init(
                    Cipher.DECRYPT_MODE,
                    chiave,
                    GCMParameterSpec(128, cifrato, 0, BYTE_IV),
                )
            }
        } catch (_: KeyPermanentlyInvalidatedException) {
            // Sono cambiate le impronte del telefono.
            togli(id)
            result.error("nonValida", null, null)
            return
        } catch (e: Exception) {
            result.error("errore", descrivi(e), null)
            return
        }
        chiedi(call, cipher, result) { sbloccato ->
            sbloccato.updateAAD(id.toByteArray())
            sbloccato.doFinal(cifrato, BYTE_IV, cifrato.size - BYTE_IV)
        }
    }

    @TargetApi(Build.VERSION_CODES.P)
    private fun nuovaChiave(id: String): SecretKey {
        val spec = KeyGenParameterSpec.Builder(
            alias(id),
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            // Di norma vale per un solo uso dopo ogni impronta.
            .setUserAuthenticationRequired(true)
            .setInvalidatedByBiometricEnrollment(true)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            // Solo biometria, non il PIN del telefono.
            spec.setUserAuthenticationParameters(0, KeyProperties.AUTH_BIOMETRIC_STRONG)
        }
        return KeyGenerator
            .getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            .apply { init(spec.build()) }
            .generateKey()
    }

    /**
     * Mostra la finestra di sistema; con l'impronta giusta risponde con [usa].
     *
     * Prima dell'impronta sul [cipher] si può chiamare solo `init`: ogni altra
     * operazione, anche `updateAAD`, usa la chiave e il Keystore la rifiuta.
     */
    @TargetApi(Build.VERSION_CODES.P)
    private fun chiedi(
        call: MethodCall,
        cipher: Cipher,
        result: MethodChannel.Result,
        seNonRiesce: () -> Unit = {},
        usa: (Cipher) -> ByteArray,
    ) {
        inCorso = true
        fun fallisci(codice: String, messaggio: String?) {
            // Il pulsante e il sistema possono avvisare entrambi.
            if (!inCorso) return
            inCorso = false
            seNonRiesce()
            result.error(codice, messaggio, null)
        }

        val esecutore = activity.mainExecutor
        val finestra = BiometricPrompt.Builder(activity)
            .setTitle(call.argument<String>("titolo") ?: "DuckySaving")
            .setSubtitle(call.argument<String>("budget") ?: "")
            .setNegativeButton(call.argument<String>("annulla") ?: "OK", esecutore) { _, _ ->
                fallisci("annullata", null)
            }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            finestra.setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG)
        }
        val risposta = object : BiometricPrompt.AuthenticationCallback() {
            override fun onAuthenticationSucceeded(esito: BiometricPrompt.AuthenticationResult) {
                if (!inCorso) return
                try {
                    val dati = usa(checkNotNull(esito.cryptoObject?.cipher))
                    inCorso = false
                    result.success(dati)
                } catch (e: Exception) {
                    fallisci("errore", descrivi(e))
                }
            }

            override fun onAuthenticationError(codice: Int, messaggio: CharSequence?) {
                val annullata = codice == BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED ||
                    codice == BiometricPrompt.BIOMETRIC_ERROR_CANCELED
                fallisci(if (annullata) "annullata" else "errore", messaggio?.toString())
            }
        }
        try {
            finestra.build().authenticate(
                BiometricPrompt.CryptoObject(cipher),
                CancellationSignal(),
                esecutore,
                risposta,
            )
        } catch (e: Exception) {
            fallisci("errore", descrivi(e))
        }
    }

    private companion object {
        const val TRASFORMAZIONE = "AES/GCM/NoPadding"

        /** Il Keystore usa sempre un IV di 12 byte per GCM. */
        const val BYTE_IV = 12
    }
}
