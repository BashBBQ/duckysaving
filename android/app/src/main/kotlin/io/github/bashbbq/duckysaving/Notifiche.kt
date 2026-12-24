package io.github.bashbbq.duckysaving

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * Promemoria preparati dall'app e mostrati da Android all'ora giusta
 * (DECISIONI.md, voce 83).
 *
 * Il piano di ogni budget sta nelle SharedPreferences "notifiche", fuori dal
 * backup. C'è una sola sveglia, per il promemoria più vicino: quando suona
 * [RicevitoreNotifiche] mostra quelli arrivati e mette la prossima. Non è
 * una sveglia esatta, quindi non serve un permesso in più.
 */
class ArchivioNotifiche(private val contesto: Context) {
    private val archivio =
        contesto.getSharedPreferences("notifiche", Context.MODE_PRIVATE)
    private val gestore = contesto.getSystemService(NotificationManager::class.java)

    var accese: Boolean
        get() = archivio.getBoolean(ACCESE, false)
        set(valore) = archivio.edit().putBoolean(ACCESE, valore).apply()

    fun permesse(): Boolean = gestore.areNotificationsEnabled()

    /** Sostituisce il piano del budget; via anche le notifiche già mostrate:
     *  con l'app aperta ci sono gli avvisi nel Budget. */
    fun pianifica(id: String, canale: String, budget: String, promemoria: List<Map<String, Any?>>) {
        nascondi(id)
        val voci = JSONArray()
        for (p in promemoria) {
            voci.put(
                JSONObject()
                    .put("chiave", p["chiave"])
                    .put("quando", (p["quando"] as Number).toLong())
                    .put("titolo", p["titolo"])
                    .put("testo", p["testo"])
            )
        }
        archivio.edit()
            .putString(CANALE, canale)
            .putString(PIANO + id, JSONObject().put("budget", budget).put("voci", voci).toString())
            .commit()
        programma()
    }

    fun togli(id: String) {
        nascondi(id)
        archivio.edit().remove(PIANO + id).commit()
        programma()
    }

    fun spegni() {
        archivio.edit().clear().commit()
        gestore.cancelAll()
        programma()
    }

    private fun nascondi(id: String) {
        for (n in gestore.activeNotifications) {
            if (n.tag?.startsWith("$id/") == true) gestore.cancel(n.tag, n.id)
        }
    }

    private fun piani(): Map<String, JSONObject> = archivio.all
        .filterKeys { it.startsWith(PIANO) }
        .map { (k, v) -> k.removePrefix(PIANO) to JSONObject(v as String) }
        .toMap()

    /** Mostra i promemoria arrivati, li toglie dal piano e mette la prossima sveglia. */
    fun mostraArrivati() {
        val adesso = System.currentTimeMillis()
        val scrivi = archivio.edit()
        for ((id, piano) in piani()) {
            val voci = piano.getJSONArray("voci")
            val restano = JSONArray()
            for (i in 0 until voci.length()) {
                val v = voci.getJSONObject(i)
                if (v.getLong("quando") > adesso) {
                    restano.put(v)
                } else if (accese && permesse()) {
                    mostra(id, piano.getString("budget"), v)
                }
            }
            scrivi.putString(PIANO + id, piano.put("voci", restano).toString())
        }
        // Subito su disco: finito il ricevitore il processo può sparire.
        scrivi.commit()
        programma()
    }

    @Suppress("DEPRECATION")
    private fun mostra(id: String, budget: String, voce: JSONObject) {
        val costruttore = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            gestore.createNotificationChannel(
                NotificationChannel(
                    "promemoria",
                    archivio.getString(CANALE, null) ?: "DuckySaving",
                    NotificationManager.IMPORTANCE_DEFAULT
                )
            )
            Notification.Builder(contesto, "promemoria")
        } else {
            Notification.Builder(contesto)
        }
        val apri = contesto.packageManager.getLaunchIntentForPackage(contesto.packageName)
        val testo = voce.getString("testo")
        gestore.notify(
            "$id/${voce.getString("chiave")}",
            1,
            costruttore
                .setSmallIcon(R.drawable.ic_notifica)
                .setContentTitle(voce.getString("titolo"))
                .setContentText(testo)
                .setStyle(Notification.BigTextStyle().bigText(testo))
                .setSubText(budget)
                .setVisibility(Notification.VISIBILITY_PRIVATE)
                .setAutoCancel(true)
                .setContentIntent(
                    PendingIntent.getActivity(
                        contesto,
                        0,
                        apri,
                        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
                    )
                )
                .build()
        )
    }

    private fun programma() {
        val sveglie = contesto.getSystemService(AlarmManager::class.java)
        val intento = PendingIntent.getBroadcast(
            contesto,
            0,
            Intent(contesto, RicevitoreNotifiche::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val prossima = if (!accese) {
            null
        } else {
            piani().values.flatMap { p ->
                val voci = p.getJSONArray("voci")
                (0 until voci.length()).map { voci.getJSONObject(it).getLong("quando") }
            }.minOrNull()
        }
        if (prossima == null) {
            sveglie.cancel(intento)
        } else {
            sveglie.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, prossima, intento)
        }
    }

    private companion object {
        const val ACCESE = "accese"
        const val CANALE = "canale"
        const val PIANO = "piano/"
    }
}

/** La sveglia, e i momenti in cui Android dimentica le sveglie: riavvio,
 *  aggiornamento dell'app, ora o fuso cambiati. */
class RicevitoreNotifiche : BroadcastReceiver() {
    override fun onReceive(contesto: Context, intento: Intent) {
        ArchivioNotifiche(contesto).mostraArrivati()
    }
}

/** Le chiamate dell'app (`lib/ui/notifiche.dart`). */
class CanaleNotifiche(private val activity: Activity) : MethodChannel.MethodCallHandler {
    private val notifiche = ArchivioNotifiche(activity.applicationContext)

    /** Chi aspetta la risposta alla richiesta di permesso. */
    private var inAttesa: MethodChannel.Result? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "attive" -> result.success(notifiche.accese && notifiche.permesse())
            "accendi" -> accendi(result)
            "spegni" -> {
                notifiche.spegni()
                result.success(null)
            }
            "pianifica" -> {
                notifiche.pianifica(
                    call.argument<String>("id")!!,
                    call.argument<String>("canale")!!,
                    call.argument<String>("budget")!!,
                    call.argument<List<Map<String, Any?>>>("promemoria")!!
                )
                result.success(null)
            }
            "togli" -> {
                notifiche.togli(call.argument<String>("id")!!)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun accendi(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            if (inAttesa != null) {
                result.success(false)
                return
            }
            inAttesa = result
            activity.requestPermissions(
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                RICHIESTA
            )
            return
        }
        concludi(result)
    }

    /** La risposta dell'utente; falso se la richiesta non è di qui. */
    fun permessoDeciso(richiesta: Int): Boolean {
        if (richiesta != RICHIESTA) return false
        inAttesa?.let { concludi(it) }
        inAttesa = null
        return true
    }

    private fun concludi(result: MethodChannel.Result) {
        val permesse = notifiche.permesse()
        notifiche.accese = permesse
        result.success(permesse)
    }

    private companion object {
        const val RICHIESTA = 8301
    }
}
