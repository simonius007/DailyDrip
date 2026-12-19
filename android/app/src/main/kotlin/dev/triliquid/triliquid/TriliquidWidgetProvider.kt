package dev.triliquid.triliquid

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

/**
 * Homescreen-Widget in drei Größen:
 *  - klein (1 Zeile): Mini-Kugel, Menge, Plus-Knopf
 *  - mittel (2×2): große Wasserkugel, wechselnde Infos, Knopf mit letzter Menge
 *  - breit (ab 4 Spalten): Kugel + Menge + bis zu 4 Gefäße zum Antippen
 *
 * Bei neuer Menge füllt sich die Kugel animiert (Bildfolge), nach einem Tipp
 * erscheint kurz ein Häkchen.
 */
class TriliquidWidgetProvider : HomeWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val pending = goAsync()
        val longest = renderAll(context, appWidgetIds)
        Handler(Looper.getMainLooper()).postDelayed({ pending.finish() }, longest + 100)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        val state = WidgetState.read(context, HomeWidgetPlugin.getData(context))
        render(context, appWidgetManager, appWidgetId, state, Handler(Looper.getMainLooper()), animate = false)
    }

    companion object {
    /** Pro Widget: Token der laufenden Animation und zuletzt gezeigter Füllstand. */
    private val tokens = HashMap<Int, Any>()
    private val shown = HashMap<Int, Float>()

    /** Alle (oder die angegebenen) Widgets neu zeichnen; liefert die Animationsdauer in ms. */
    fun renderAll(context: Context, ids: IntArray? = null): Long {
        val mgr = AppWidgetManager.getInstance(context)
        val all = ids ?: mgr.getAppWidgetIds(android.content.ComponentName(context, TriliquidWidgetProvider::class.java))
        val handler = Handler(Looper.getMainLooper())
        val state = WidgetState.read(context, HomeWidgetPlugin.getData(context))
        var longest = 0L
        for (id in all) longest = max(longest, render(context, mgr, id, state, handler, animate = true))
        return longest
    }

    /** Zeichnet ein Widget; liefert die Dauer laufender Animationen in ms. */
    fun render(
        context: Context,
        mgr: AppWidgetManager,
        id: Int,
        state: WidgetState,
        handler: Handler,
        animate: Boolean,
    ): Long {
        val size = WidgetSize.of(mgr, id)
        val anim = context.getSharedPreferences("triliquid_widget_anim", Context.MODE_PRIVATE)
        // Laufende Animation dieses Widgets abbrechen und beim aktuell sichtbaren
        // Stand weitermachen – so fühlen sich schnelle Mehrfach-Tipps flüssig an.
        tokens[id]?.let { handler.removeCallbacksAndMessages(it) }
        val token = Any()
        tokens[id] = token
        val from = if (animate) shown[id] ?: anim.getFloat("p_$id", state.progress) else state.progress
        val to = state.progress
        anim.edit().putFloat("p_$id", to).apply()
        fun post(delay: Long, block: () -> Unit) =
            handler.postAtTime({ block() }, token, android.os.SystemClock.uptimeMillis() + delay)

        val now = System.currentTimeMillis()
        val sinceAdd = now - state.addedAt
        val showCheck = sinceAdd in 0..2500

        // Hintergrund nur einmal zeichnen und für alle Animationsbilder wiederverwenden.
        val art = Views.Art(context, size, state)
        val animating = animate && abs(to - from) > 0.0005f
        mgr.updateAppWidget(id, Views.build(context, size, state, from, if (animating) 1f else 0f, 0f, showCheck, art))
        shown[id] = from
        var duration = 0L

        // Jedes Bild ist ein vollständiges Update: Teil-Updates werden von manchen
        // Launchern als Neuaufbau aus dem XML behandelt (Texte/Icons gingen verloren).
        if (animating) {
            val frames = 12
            val frameMs = 45L
            for (f in 1..frames) {
                post(f * frameMs) {
                    val t = f / frames.toFloat()
                    val e = 1f - (1f - t).pow(3)
                    val p = if (f == frames) to else from + (to - from) * e
                    val check = showCheck && System.currentTimeMillis() - state.addedAt < 2500
                    mgr.updateAppWidget(id, Views.build(context, size, state, p, 1f - t, f * 0.5f, check, art))
                    shown[id] = p
                }
            }
            duration = frames * frameMs
        }
        if (showCheck) {
            val wait = 2600 - sinceAdd
            val at = max(wait, duration + 80)
            post(at) {
                mgr.updateAppWidget(id, Views.build(context, size, state, to, 0f, 0f, false, art))
            }
            duration = max(duration, at)
        }
        return duration
    }
    }
}

/** Alle Daten, die Flutter für das Widget hinterlegt. */
data class WidgetState(
    val total: Int,
    val goal: Int,
    val cupMl: Int,
    val cupIcon: String,
    val cups: List<Pair<Int, String>>,
    val streak: Int,
    val last: String,
    val wakeMinutes: Int,
    val sleepMinutes: Int,
    val dark: Boolean,
    val waterTop: Int,
    val waterBottom: Int,
    val bg: Int,
    val card: Int,
    val primary: Int,
    val addedAt: Long,
) {
    val progress: Float get() = total / goal.coerceAtLeast(1).toFloat()
    val textPrimary: Int get() = if (dark) 0xFFF2F6FF.toInt() else 0xFF0E1A31.toInt()
    val textSecondary: Int get() = if (dark) 0xFF9EABC4.toInt() else 0xFF5B6B86.toInt()

    /**
     * Soll-Menge zum aktuellen Zeitpunkt bei gleichmäßigem Trinken zwischen
     * Aufstehen und Schlafengehen (minus 1 h) – wie `Stats.expectedByNow` in Dart.
     */
    fun expectedNow(): Int {
        val c = java.util.Calendar.getInstance()
        val now = c.get(java.util.Calendar.HOUR_OF_DAY) * 60 + c.get(java.util.Calendar.MINUTE)
        var end = sleepMinutes - 60
        if (end <= wakeMinutes) end += 24 * 60
        if (now <= wakeMinutes) return 0
        if (now >= end) return goal
        return (goal.toLong() * (now - wakeMinutes) / (end - wakeMinutes)).toInt()
    }

    companion object {
        fun read(context: Context, p: SharedPreferences): WidgetState {
            fun int(key: String, fb: Int) = (p.all[key] as? Number)?.toInt() ?: fb
            fun long(key: String, fb: Long) = (p.all[key] as? Number)?.toLong() ?: fb
            fun str(key: String, fb: String) = p.all[key] as? String ?: fb

            val today = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
            val sameDay = str("tl_day", "") == today
            val dark = when (str("tl_theme", "system")) {
                "dark" -> true
                "light" -> false
                else -> (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
                    Configuration.UI_MODE_NIGHT_YES
            }
            val cups = str("tl_cups", "100|drop;250|glass;330|mug;500|bottle").split(";").mapNotNull {
                val parts = it.split("|")
                val ml = parts.getOrNull(0)?.toIntOrNull() ?: return@mapNotNull null
                ml to (parts.getOrNull(1) ?: "glass")
            }
            return WidgetState(
                total = if (sameDay) int("tl_total", 0) else 0,
                goal = int("tl_goal", 2000),
                cupMl = int("tl_cup", 330),
                cupIcon = str("tl_cup_icon", "mug"),
                cups = cups,
                streak = int("tl_streak", 0),
                last = if (sameDay) str("tl_last", "") else "",
                wakeMinutes = int("tl_wake", 7 * 60),
                sleepMinutes = int("tl_sleep", 22 * 60 + 30),
                dark = dark,
                waterTop = int(if (dark) "tl_c_top_d" else "tl_c_top_l", 0xFF4AA8FF.toInt()),
                waterBottom = int(if (dark) "tl_c_bottom_d" else "tl_c_bottom_l", 0xFF1748C9.toInt()),
                bg = int(if (dark) "tl_c_bg_d" else "tl_c_bg_l", if (dark) 0xFF060E1D.toInt() else 0xFFF4F8FF.toInt()),
                card = if (dark) int("tl_c_card_d", 0xFF0E1A31.toInt()) else 0xFFFFFFFF.toInt(),
                primary = int(if (dark) "tl_c_primary_d" else "tl_c_primary_l", 0xFF2F80FF.toInt()),
                addedAt = long("tl_added_at", 0L),
            )
        }
    }
}

enum class Kind { SMALL, MEDIUM, WIDE }

data class WidgetSize(val widthDp: Int, val heightDp: Int) {
    val kind: Kind
        get() = when {
            heightDp < 100 -> Kind.SMALL
            widthDp >= 240 -> Kind.WIDE
            else -> Kind.MEDIUM
        }

    val layout: Int
        get() = when (kind) {
            Kind.SMALL -> R.layout.widget_small
            Kind.MEDIUM -> R.layout.widget_medium
            Kind.WIDE -> R.layout.widget_wide
        }

    /** Kantenlänge der Kugel in dp. */
    val gaugeDp: Int
        get() = when (kind) {
            Kind.SMALL -> (heightDp - 14).coerceIn(34, 72)
            Kind.MEDIUM -> min(widthDp - 24, heightDp - 24 - 18 - 48).coerceIn(56, 170)
            Kind.WIDE -> (heightDp - 28).coerceIn(64, 170)
        }

    companion object {
        fun of(mgr: AppWidgetManager, id: Int): WidgetSize {
            val o = mgr.getAppWidgetOptions(id)
            val w = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH).takeIf { it > 0 } ?: 170
            val h = o.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT).takeIf { it > 0 } ?: 170
            return WidgetSize(w, h)
        }
    }
}

object Views {
    private fun addIntent(context: Context, ml: Int) = WidgetAddReceiver.pendingIntent(context, ml)

    fun cupIcon(key: String): Int = when (key) {
        "glass", "wine" -> R.drawable.ic_cup_glass
        "mug", "jug" -> R.drawable.ic_cup_mug
        "bottle", "sport" -> R.drawable.ic_cup_bottle
        else -> R.drawable.ic_cup_drop
    }

    fun formatMl(ml: Int): String {
        if (ml < 1000) return "$ml ml"
        val pattern = when {
            ml % 1000 == 0 -> "%.0f L"
            ml % 100 == 0 -> "%.1f L"
            else -> "%.2f L"
        }
        return String.format(Locale.GERMANY, pattern, ml / 1000.0)
    }

    private fun flipTexts(s: WidgetState, wide: Boolean): List<String> {
        val remaining = s.goal - s.total
        val behind = s.expectedNow() - s.total
        return listOf(
            // Plan-Status (wie die Statuszeile in der App, mit 100 ml Toleranz)
            when {
                remaining <= 0 -> "Ziel erreicht – stark! 🎉"
                behind <= 100 -> if (wide) "✅ Im Plan · noch ${formatMl(remaining)}" else "✅ Im Plan"
                wide -> "⏳ ${formatMl(behind)} hinter dem Plan"
                else -> "⏳ ${formatMl(behind)} hinterher"
            },
            if (s.streak > 0) "🔥 ${s.streak} ${if (s.streak == 1) "Tag" else "Tage"} in Folge" else "💧 Starte heute deine Serie",
            if (s.last.isNotEmpty()) "Zuletzt ${s.last}" else "Noch nichts getrunken",
            when {
                remaining < 0 -> "💪 ${formatMl(-remaining)} über dem Ziel"
                remaining == 0 -> "🎯 Punktlandung beim Ziel"
                wide -> "Noch ${formatMl(remaining)} bis zum Ziel"
                else -> "Noch ${formatMl(remaining)}"
            },
        )
    }

    /** Vorgerenderte, unveränderliche Bitmaps eines Widgets. */
    class Art(context: Context, size: WidgetSize, s: WidgetState) {
        val background: android.graphics.Bitmap = dev.triliquid.triliquid.Art.background(context, size, s)
        val button: android.graphics.Bitmap = when (size.kind) {
            Kind.SMALL -> dev.triliquid.triliquid.Art.pill(context, 44, 44, s)
            else -> dev.triliquid.triliquid.Art.pill(context, (size.widthDp - 24).coerceAtLeast(40), 40, s)
        }
    }

    fun build(
        context: Context,
        size: WidgetSize,
        s: WidgetState,
        gaugeProgress: Float,
        slosh: Float,
        phase: Float,
        check: Boolean,
        art: Art = Art(context, size, s),
    ): RemoteViews {
        val rv = RemoteViews(context.packageName, size.layout)
        rv.setImageViewBitmap(R.id.bg, art.background)
        rv.setImageViewBitmap(R.id.gauge, Gauge.draw(context, size, s, gaugeProgress, slosh, phase))
        rv.setOnClickPendingIntent(R.id.root, HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))

        when (size.kind) {
            Kind.SMALL -> {
                rv.setTextViewText(R.id.amount, formatMl(s.total))
                rv.setTextColor(R.id.amount, s.textPrimary)
                rv.setTextViewText(R.id.goal, "von ${formatMl(s.goal)}")
                rv.setTextColor(R.id.goal, s.textSecondary)
                rv.setImageViewBitmap(R.id.add_bg, art.button)
                rv.setImageViewResource(R.id.add_icon, if (check) R.drawable.ic_widget_check else R.drawable.ic_widget_plus)
                rv.setOnClickPendingIntent(R.id.add, addIntent(context, s.cupMl))
            }
            Kind.MEDIUM -> {
                flipTexts(s, false).forEachIndexed { i, t -> setFlip(rv, i, t, s) }
                rv.setImageViewBitmap(R.id.pill_bg, art.button)
                rv.setImageViewResource(R.id.pill_icon, if (check) R.drawable.ic_widget_check else cupIcon(s.cupIcon))
                rv.setTextViewText(R.id.pill_text, if (check) "Eingetragen" else "+ ${formatMl(s.cupMl)}")
                rv.setOnClickPendingIntent(R.id.pill, addIntent(context, s.cupMl))
            }
            Kind.WIDE -> {
                rv.setTextViewText(R.id.amount, formatMl(s.total))
                rv.setTextColor(R.id.amount, s.textPrimary)
                rv.setTextViewText(R.id.goal, "von ${formatMl(s.goal)}")
                rv.setTextColor(R.id.goal, s.textSecondary)
                flipTexts(s, true).forEachIndexed { i, t -> setFlip(rv, i, t, s) }
                val chipIds = listOf(R.id.cup1, R.id.cup2, R.id.cup3, R.id.cup4)
                val iconIds = listOf(R.id.cup1_icon, R.id.cup2_icon, R.id.cup3_icon, R.id.cup4_icon)
                val textIds = listOf(R.id.cup1_text, R.id.cup2_text, R.id.cup3_text, R.id.cup4_text)
                val chipBg = if (s.dark) R.drawable.widget_chip_dark else R.drawable.widget_chip_light
                for (i in 0 until 4) {
                    val cup = s.cups.getOrNull(i)
                    if (cup == null) {
                        rv.setViewVisibility(chipIds[i], View.GONE)
                        continue
                    }
                    val (ml, icon) = cup
                    val highlight = ml == s.cupMl
                    val justAdded = check && highlight
                    rv.setViewVisibility(chipIds[i], View.VISIBLE)
                    rv.setInt(chipIds[i], "setBackgroundResource", chipBg)
                    rv.setImageViewResource(iconIds[i], if (justAdded) R.drawable.ic_widget_check else cupIcon(icon))
                    rv.setInt(iconIds[i], "setColorFilter", if (highlight) s.waterTop else s.textSecondary)
                    rv.setTextViewText(textIds[i], formatMl(ml))
                    rv.setTextColor(textIds[i], if (highlight) s.textPrimary else s.textSecondary)
                    rv.setOnClickPendingIntent(chipIds[i], addIntent(context, ml))
                }
            }
        }
        return rv
    }

    private fun setFlip(rv: RemoteViews, i: Int, text: String, s: WidgetState) {
        val id = listOf(R.id.flip1, R.id.flip2, R.id.flip3, R.id.flip4)[i]
        rv.setTextViewText(id, text)
        rv.setTextColor(id, s.textSecondary)
    }
}
