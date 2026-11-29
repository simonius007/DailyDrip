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
 * 1. Sofort: Widget-Stand lokal hochzählen und animiert neu zeichnen.
 * 2. Danach: kurz einen Flutter-Hintergrundlauf starten, der den Eintrag in die
 *    Datenbank schreibt und die Erinnerungen neu plant.
 *
 * Bewusst ohne WorkManager – dessen Ein-/Ausschalten von App-Komponenten lässt
 * Android alle Widgets kurz auf das leere Grund-Layout zurücksetzen.
 */
class WidgetAddReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {
        val ml = intent.getIntExtra(EXTRA_ML, 0)
        if (ml <= 0) return
        val pending = goAsync()
        val app = context.applicationContext

        applyOptimistically(app, ml)
        val animation = TriliquidWidgetProvider.renderAll(app)

        var finished = false
        val handler = Handler(Looper.getMainLooper())
        fun finish() {
            if (finished) return
            finished = true
            pending.finish()
        }
        // Sicherheitsnetz: spätestens nach 9 s beenden (Android-Limit für Receiver).
        handler.postDelayed({ finish() }, 9000)
        DartRunner.addDrink(app, ml) {
            handler.postDelayed({ finish() }, maxOf(0L, animation - 200))
        }
    }

    private fun applyOptimistically(context: Context, ml: Int) {
        val prefs = HomeWidgetPlugin.getData(context)
        val all = prefs.all
        val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
        val sameDay = all["tl_day"] == today
        val total = if (sameDay) ((all["tl_total"] as? Number)?.toInt() ?: 0) else 0
        val icon = (all["tl_cups"] as? String ?: "").split(";")
            .map { it.split("|") }
            .firstOrNull { it.getOrNull(0)?.toIntOrNull() == ml }
            ?.getOrNull(1) ?: "drop"
        val now = Calendar.getInstance()
        val time = String.format(Locale.GERMANY, "%02d:%02d", now.get(Calendar.HOUR_OF_DAY), now.get(Calendar.MINUTE))
        prefs.edit()
            .putString("tl_day", today)
            .putInt("tl_total", total + ml)
            .putInt("tl_cup", ml)
            .putString("tl_cup_icon", icon)
            .putString("tl_last", "$time Uhr · ${Views.formatMl(ml)}")
            .putLong("tl_added_at", System.currentTimeMillis())
            .apply()
    }

    companion object {
        private const val ACTION = "dev.triliquid.triliquid.WIDGET_ADD"
        private const val EXTRA_ML = "ml"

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

/** Startet eine kurzlebige Flutter-Engine mit dem Einstiegspunkt `widgetAddEntrypoint`. */
object DartRunner {
    private const val TAG = "TriliquidWidget"

    fun addDrink(context: Context, ml: Int, onDone: () -> Unit) {
        val handler = Handler(Looper.getMainLooper())
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(context)
            loader.ensureInitializationCompleteAsync(context, null, handler) {
                var engine: FlutterEngine? = null
                fun done() {
                    engine?.destroy()
                    engine = null
                    onDone()
                }
                try {
                    val e = FlutterEngine(context)
                    engine = e
                    MethodChannel(e.dartExecutor.binaryMessenger, "triliquid/widget_add")
                        .setMethodCallHandler { call, result ->
                            result.success(null)
                            if (call.method == "done") handler.post { done() }
                        }
                    e.dartExecutor.executeDartEntrypoint(
                        DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "widgetAddEntrypoint"),
                        listOf(ml.toString()),
                    )
                    // Falls Dart sich nicht meldet: Engine nach 8 s aufräumen.
                    handler.postDelayed({ if (engine != null) done() }, 8000)
                } catch (t: Throwable) {
                    Log.e(TAG, "Flutter-Hintergrundlauf fehlgeschlagen", t)
                    done()
                }
            }
        } catch (t: Throwable) {
            Log.e(TAG, "Flutter konnte nicht gestartet werden", t)
            onDone()
        }
    }
}
