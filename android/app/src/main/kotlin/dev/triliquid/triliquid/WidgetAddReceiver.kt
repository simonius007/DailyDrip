package dev.triliquid.triliquid

import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.util.Log
import es.antonborri.home_widget.HomeWidgetPlugin
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Date
import java.util.Locale

/**
 * Tipp auf ein Gefäß im Widget.
 *
 * 1. Sofort: Eintrag in die Warteschlange `tl_pending` schreiben, Widget-Stand
 *    hochzählen und animiert neu zeichnen – dann den Receiver gleich freigeben.
 *    (Android stellt Broadcasts an Manifest-Receiver nacheinander zu; ein lange
 *    offener Receiver würde jeden weiteren Tipp ausbremsen.)
 * 2. Danach arbeitet [DartRunner] die Warteschlange in einer Flutter-Engine ab.
 *
 * Die Einträge haben feste IDs (`w-<zeit>-<ml>`), daher schadet doppeltes
 * Abarbeiten nicht; was nicht mehr abgearbeitet wird (Prozess beendet), holt die
 * App beim nächsten Start nach.
 *
 * Bewusst ohne WorkManager – dessen Ein-/Ausschalten von App-Komponenten lässt
 * Android alle Widgets kurz auf das leere Grund-Layout zurücksetzen.
 */
class WidgetAddReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val ml = intent.getIntExtra(EXTRA_ML, 0)
        if (ml <= 0) return
        val app = context.applicationContext
        applyOptimistically(app, ml)
        TriliquidWidgetProvider.renderAll(app)
        DartRunner.kick(app)
    }

    private fun applyOptimistically(context: Context, ml: Int) {
        val prefs = HomeWidgetPlugin.getData(context)
        val all = prefs.all
        val nowMs = System.currentTimeMillis()
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date(nowMs))
        val sameDay = all["tl_day"] == today
        val total = if (sameDay) ((all["tl_total"] as? Number)?.toInt() ?: 0) else 0
        val icon = (all["tl_cups"] as? String ?: "").split(";")
            .map { it.split("|") }
            .firstOrNull { it.getOrNull(0)?.toIntOrNull() == ml }
            ?.getOrNull(1) ?: "drop"
        val now = Calendar.getInstance()
        val time = String.format(Locale.GERMANY, "%02d:%02d", now.get(Calendar.HOUR_OF_DAY), now.get(Calendar.MINUTE))
        val queue = (all[PENDING] as? String).orEmpty()
        prefs.edit()
            .putString(PENDING, if (queue.isEmpty()) "$ml@$nowMs" else "$queue;$ml@$nowMs")
            .putString("tl_day", today)
            .putInt("tl_total", total + ml)
            .putInt("tl_cup", ml)
            .putString("tl_cup_icon", icon)
            .putString("tl_last", "$time Uhr · ${Views.formatMl(ml)}")
            .putLong("tl_added_at", nowMs)
            .commit() // synchron, damit die Warteschlange sicher auf der Platte liegt
    }

    companion object {
        private const val ACTION = "dev.triliquid.triliquid.WIDGET_ADD"
        private const val EXTRA_ML = "ml"
        const val PENDING = "tl_pending"

        fun pendingIntent(context: Context, ml: Int): PendingIntent {
            val intent = Intent(context, WidgetAddReceiver::class.java)
                .setAction(ACTION)
                .setData(Uri.parse("triliquid://add/$ml"))
                .putExtra(EXTRA_ML, ml)
            return PendingIntent.getBroadcast(
                context,
                ml,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}

/**
 * Hält eine Flutter-Engine mit dem Einstiegspunkt `widgetAddEntrypoint` am Leben,
 * solange Tipps eintreffen. Die Engine startet nur einmal; die Warteschlange
 * geht stapelweise als `add` an Dart. Nach kurzer Ruhe folgt einmal `flush`
 * (Erinnerungen + Widget-Abgleich), dann wird die Engine beendet.
 * Alles läuft auf dem Main-Thread – wie der Receiver, daher ohne Wettlauf.
 */
object DartRunner {
    private const val TAG = "TriliquidWidget"
    private const val IDLE_MS = 1000L

    private val handler = Handler(Looper.getMainLooper())
    private lateinit var app: Context
    private var engine: FlutterEngine? = null
    private var channel: MethodChannel? = null
    private var starting = false
    private var busy = false
    private val idle = Runnable { flush() }
    private val watchdog = Runnable { shutdown() }

    /** Neue Einträge liegen in der Warteschlange. */
    fun kick(context: Context) {
        app = context.applicationContext
        handler.removeCallbacks(idle)
        handler.removeCallbacks(watchdog)
        handler.postDelayed(watchdog, 15000)
        if (channel != null) pump() else start()
    }

    private fun start() {
        if (starting) return
        starting = true
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(app)
            loader.ensureInitializationCompleteAsync(app, null, handler) {
                try {
                    val e = FlutterEngine(app)
                    engine = e
                    val ch = MethodChannel(e.dartExecutor.binaryMessenger, "triliquid/widget_add")
                    ch.setMethodCallHandler { call, result ->
                        result.success(null)
                        if (call.method == "ready") handler.post {
                            starting = false
                            channel = ch
                            pump()
                        }
                    }
                    e.dartExecutor.executeDartEntrypoint(
                        DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "widgetAddEntrypoint"),
                    )
                } catch (t: Throwable) {
                    Log.e(TAG, "Flutter-Hintergrundlauf fehlgeschlagen", t)
                    shutdown()
                }
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Flutter konnte nicht gestartet werden", t)
            shutdown()
        }
    }

    private fun takePending(): String {
        val prefs = HomeWidgetPlugin.getData(app)
        val queue = (prefs.all[WidgetAddReceiver.PENDING] as? String).orEmpty()
        return queue
    }

    /** Warteschlange stapelweise an Dart schicken (nie zwei Stapel gleichzeitig). */
    private fun pump() {
        val ch = channel ?: return
        if (busy) return
        val batch = takePending()
        if (batch.isEmpty()) {
            handler.removeCallbacks(idle)
            handler.postDelayed(idle, IDLE_MS)
            return
        }
        busy = true
        ch.invokeMethod("add", batch, object : MethodChannel.Result {
            override fun success(result: Any?) {
                // Nur die abgearbeiteten entfernen – neue Tipps kamen ggf. hinten dazu.
                val prefs = HomeWidgetPlugin.getData(app)
                val now = (prefs.all[WidgetAddReceiver.PENDING] as? String).orEmpty()
                val rest = if (now.startsWith(batch)) now.removePrefix(batch).removePrefix(";") else now
                prefs.edit().putString(WidgetAddReceiver.PENDING, rest).commit()
                next()
            }
            override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                Log.e(TAG, "Eintragen fehlgeschlagen: $errorMessage")
                shutdown() // Warteschlange bleibt erhalten, die App holt sie nach
            }
            override fun notImplemented() = shutdown()
            private fun next() {
                busy = false
                pump()
            }
        })
    }

    private fun flush() {
        val ch = channel ?: return shutdown()
        if (busy) return
        if (takePending().isNotEmpty()) return pump()
        busy = true
        ch.invokeMethod("flush", null, object : MethodChannel.Result {
            override fun success(result: Any?) = done()
            override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) = done()
            override fun notImplemented() = done()
            private fun done() {
                busy = false
                // Während des Abgleichs kam ein neuer Tipp? Dann weiter sammeln.
                if (takePending().isNotEmpty()) pump() else shutdown()
            }
        })
    }

    private fun shutdown() {
        handler.removeCallbacks(idle)
        handler.removeCallbacks(watchdog)
        engine?.destroy()
        engine = null
        channel = null
        starting = false
        busy = false
    }
}
