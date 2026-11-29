package dev.triliquid.triliquid

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.SweepGradient
import android.graphics.Typeface
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.floor
import kotlin.math.min
import kotlin.math.sin

private fun blend(a: Int, b: Int, t: Float): Int {
    val ti = 1 - t
    return Color.argb(
        (Color.alpha(a) * ti + Color.alpha(b) * t).toInt(),
        (Color.red(a) * ti + Color.red(b) * t).toInt(),
        (Color.green(a) * ti + Color.green(b) * t).toInt(),
        (Color.blue(a) * ti + Color.blue(b) * t).toInt(),
    )
}

private fun alpha(c: Int, a: Float) = Color.argb((a * 255).toInt().coerceIn(0, 255), Color.red(c), Color.green(c), Color.blue(c))

/** Manrope aus den Flutter-Assets, damit das Widget wie die App aussieht. */
object Fonts {
    private var cache: Typeface? = null
    fun bold(context: Context): Typeface = cache ?: try {
        Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/Manrope-800.ttf")
    } catch (e: Exception) {
        Typeface.create("sans-serif", Typeface.BOLD)
    }.also { cache = it }
}

/** Hintergrund und Knöpfe als Bitmaps – so können Verläufe die App-Palette übernehmen. */
object Art {
    fun background(context: Context, size: WidgetSize, s: WidgetState): Bitmap {
        val scale = 1.5f
        val w = (size.widthDp * scale).toInt().coerceAtLeast(10)
        val h = (size.heightDp * scale).toInt().coerceAtLeast(10)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val r = 24f * scale
        val rect = RectF(0f, 0f, w.toFloat(), h.toFloat())
        val clip = Path().apply { addRoundRect(rect, r, r, Path.Direction.CW) }
        c.clipPath(clip)

        val start = if (s.dark) blend(s.card, s.waterBottom, 0.22f) else Color.WHITE
        val end = if (s.dark) s.bg else blend(s.bg, s.waterTop, 0.18f)
        c.drawRect(rect, Paint().apply {
            shader = LinearGradient(w.toFloat(), 0f, 0f, h.toFloat(), start, end, Shader.TileMode.CLAMP)
        })

        // weiche Lichtflecken
        fun glow(x: Float, y: Float, radius: Float, color: Int) {
            c.drawCircle(x, y, radius, Paint().apply {
                shader = RadialGradient(x, y, radius, color, Color.TRANSPARENT, Shader.TileMode.CLAMP)
            })
        }
        glow(w * 0.95f, h * 0.0f, h * 0.95f, alpha(s.waterTop, if (s.dark) 0.30f else 0.28f))
        glow(w * 0.0f, h * 1.05f, h * 0.85f, alpha(s.waterBottom, if (s.dark) 0.22f else 0.12f))

        // dezente Wellenlinien als Wasser-Motiv
        val wave = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.2f * scale
            color = alpha(if (s.dark) Color.WHITE else s.waterBottom, if (s.dark) 0.05f else 0.07f)
        }
        for (k in 0..2) {
            val y0 = h * (0.78f + k * 0.08f)
            val p = Path()
            var x = 0f
            p.moveTo(0f, y0)
            while (x <= w) {
                p.lineTo(x, y0 + sin(x / w * 2 * PI * 1.5 + k).toFloat() * 5f * scale)
                x += 4f
            }
            c.drawPath(p, wave)
        }

        // feine Kante
        c.drawRoundRect(RectF(0.5f, 0.5f, w - 0.5f, h - 0.5f), r, r, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1f * scale
            color = alpha(if (s.dark) Color.WHITE else s.primary, 0.08f)
        })
        return bmp
    }

    /** Verlaufs-Knopf (Pille bzw. Kreis). */
    fun pill(context: Context, wDp: Int, hDp: Int, s: WidgetState): Bitmap {
        val scale = 2f
        val w = (wDp * scale).toInt().coerceAtLeast(10)
        val h = (hDp * scale).toInt().coerceAtLeast(10)
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val c = Canvas(bmp)
        val rect = RectF(0f, 0f, w.toFloat(), h.toFloat())
        val r = h / 2f
        c.drawRoundRect(rect, r, r, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(0f, 0f, w.toFloat(), h.toFloat(), s.waterTop, s.waterBottom, Shader.TileMode.CLAMP)
        })
        // Glanz oben
        c.save()
        c.clipPath(Path().apply { addRoundRect(rect, r, r, Path.Direction.CW) })
        c.drawRect(0f, 0f, w.toFloat(), h * 0.5f, Paint().apply {
            shader = LinearGradient(0f, 0f, 0f, h * 0.5f, alpha(Color.WHITE, 0.22f), Color.TRANSPARENT, Shader.TileMode.CLAMP)
        })
        c.restore()
        return bmp
    }
}

/** Die Wasserkugel – angelehnt an die Kugel in der App. */
object Gauge {
    private val laps: (WidgetState) -> List<Pair<Int, Int>> = { s ->
        listOf(
            s.waterTop to s.waterBottom,
            0xFF6EE7C8.toInt() to 0xFF22C3A6.toInt(),
            0xFFFFC56E.toInt() to 0xFFFF8A3D.toInt(),
            0xFFF9A8D4.toInt() to 0xFFEC4899.toInt(),
            0xFFC4B5FD.toInt() to 0xFF8B5CF6.toInt(),
        )
    }

    private val bubbles = listOf(
        floatArrayOf(0.30f, 0.80f, 0.040f), floatArrayOf(0.62f, 0.70f, 0.028f), floatArrayOf(0.45f, 0.90f, 0.022f),
        floatArrayOf(0.72f, 0.86f, 0.034f), floatArrayOf(0.22f, 0.62f, 0.020f), floatArrayOf(0.55f, 0.58f, 0.018f),
    )

    fun draw(context: Context, size: WidgetSize, s: WidgetState, progress: Float, slosh: Float, phase: Float): Bitmap {
        val scale = min(context.resources.displayMetrics.density, 2.75f)
        val px = (size.gaugeDp * scale).toInt().coerceAtLeast(16)
        val bmp = Bitmap.createBitmap(px, px, Bitmap.Config.ARGB_8888)
        bmp.density = (scale * 160).toInt()
        val c = Canvas(bmp)
        val f = px.toFloat()
        val cx = f / 2
        val ring = f * (if (size.kind == Kind.SMALL) 0.09f else 0.072f)
        val ringR = cx - ring / 2 - f * 0.01f
        val ringRect = RectF(cx - ringR, cx - ringR, cx + ringR, cx + ringR)
        val p = progress.coerceAtLeast(0f)

        // Ring-Spur
        c.drawCircle(cx, cx, ringR, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = ring
            color = alpha(if (s.dark) Color.WHITE else s.waterTop, if (s.dark) 0.10f else 0.20f)
        })
        drawLaps(c, s, p, cx, ringR, ringRect, ring)

        // Innenfläche
        val innerR = ringR - ring * 1.35f
        val inner = Path().apply { addCircle(cx, cx, innerR, Path.Direction.CW) }
        c.drawCircle(cx, cx, innerR, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            color = alpha(if (s.dark) Color.WHITE else s.waterTop, if (s.dark) 0.06f else 0.10f)
        })

        // Wasser
        val level = if (p <= 0f) 0f else 0.05f + 0.95f * p.coerceAtMost(1f)
        val top = cx + innerR - 2 * innerR * level
        val amp = innerR * 0.065f * (1f + 2.6f * slosh)
        val front = wave(cx, innerR, top, amp, phase, 1.4f, 0f)
        c.save()
        c.clipPath(inner)
        if (level > 0f) {
            c.drawPath(wave(cx, innerR, top, amp * 1.1f, -phase * 1.3f, 1.1f, 1.6f), Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = alpha(s.waterTop, 0.45f)
            })
            c.drawPath(front, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                shader = LinearGradient(0f, top - amp, 0f, cx + innerR, s.waterTop, s.waterBottom, Shader.TileMode.CLAMP)
            })
            // Bläschen
            c.save()
            c.clipPath(front)
            val bubble = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = alpha(Color.WHITE, 0.30f) }
            for (b in bubbles) {
                val frac = (((b[1] - phase * 0.03f) % 1f) + 1f) % 1f
                val y = top + (cx + innerR - top) * frac
                c.drawCircle(cx - innerR + 2 * innerR * b[0], y, f * b[2] * 0.5f, bubble)
            }
            c.restore()
            // Lichtkante an der Oberfläche
            c.drawPath(wave(cx, innerR, top, amp, phase, 1.4f, 0f, closed = false), Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = f * 0.008f
                color = alpha(Color.WHITE, 0.4f)
            })
        }
        // Glanzlicht
        c.drawCircle(cx, cx, innerR, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = RadialGradient(cx - innerR * 0.45f, cx - innerR * 0.55f, innerR * 0.9f,
                alpha(Color.WHITE, if (s.dark) 0.07f else 0.25f), Color.TRANSPARENT, Shader.TileMode.CLAMP)
        })
        c.restore()

        // Text – außerhalb des Wassers in Textfarbe, im Wasser weiß
        val pct = "${(p * 100).toInt()} %"
        // während der Animation zählt die Menge mit
        val shownMl = if (kotlin.math.abs(p - s.progress) < 0.0005f) s.total else ((p * s.goal) / 10).toInt() * 10
        val lines: List<Pair<String, Float>> = when (size.kind) {
            Kind.MEDIUM -> listOf(Views.formatMl(shownMl) to 0.19f, "von ${Views.formatMl(s.goal)}" to 0.085f, pct to 0.075f)
            Kind.WIDE -> listOf(pct to 0.21f, "geschafft" to 0.08f)
            Kind.SMALL -> listOf("${(p * 100).toInt()}%" to 0.24f)
        }
        val font = Fonts.bold(context)
        val maxWidth = innerR * 1.62f
        val paints = lines.map { (text, sz) ->
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = font
                textSize = f * sz
                textAlign = Paint.Align.CENTER
                // zu breite Texte (z. B. „1437 %") passend verkleinern
                val w = measureText(text)
                if (w > maxWidth) textSize *= maxWidth / w
            }
        }
        val gap = f * 0.02f
        val heights = paints.map { it.fontMetrics.let { m -> m.descent - m.ascent } }
        val totalH = heights.sum() + gap * (lines.size - 1)
        fun drawText(color: Int) {
            var y = cx - totalH / 2
            lines.forEachIndexed { i, (text, _) ->
                val paint = paints[i]
                paint.color = if (i == 0) color else alpha(color, 0.78f)
                y += -paint.fontMetrics.ascent
                c.drawText(text, cx, y, paint)
                y += paint.fontMetrics.descent + gap
            }
        }
        drawText(s.textPrimary)
        if (level > 0f) {
            c.save()
            c.clipPath(inner)
            c.clipPath(front)
            drawText(Color.WHITE)
            c.restore()
        }
        return bmp
    }

    private fun wave(cx: Float, r: Float, top: Float, amp: Float, phase: Float, freq: Float, shift: Float, closed: Boolean = true): Path {
        val path = Path()
        val left = cx - r
        val width = 2 * r
        val steps = 40
        for (i in 0..steps) {
            val x = left + width * i / steps
            val y = top + amp * sin((i / steps.toFloat()) * 2 * PI * freq + phase + shift).toFloat()
            if (i == 0) path.moveTo(x, y) else path.lineTo(x, y)
        }
        if (closed) {
            path.lineTo(left + width, cx + r + 2)
            path.lineTo(left, cx + r + 2)
            path.close()
        }
        return path
    }

    private fun drawLaps(c: Canvas, s: WidgetState, progress: Float, cx: Float, r: Float, rect: RectF, width: Float) {
        if (progress <= 0f) return
        val colors = laps(s)
        var lap = floor(progress).toInt()
        var rem = progress - lap
        if (rem < 0.0005f) {
            lap -= 1
            rem = 1f
        }
        fun sweep(a: Int, b: Int, full: Boolean, portion: Float): Shader =
            SweepGradient(cx, cx, if (full) intArrayOf(a, b, a) else intArrayOf(a, b, b),
                if (full) null else floatArrayOf(0f, portion.coerceIn(0.001f, 1f), 1f)).also {
                val m = android.graphics.Matrix()
                m.setRotate(-90f, cx, cx)
                it.setLocalMatrix(m)
            }

        if (lap >= 1) {
            val (a, b) = colors[(lap - 1) % colors.size]
            c.drawCircle(cx, cx, r, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = width
                shader = sweep(a, b, true, 1f)
            })
        }
        val (a, b) = colors[lap % colors.size]
        val angle = 360f * rem
        val endRad = Math.toRadians((-90 + angle).toDouble())
        val ex = cx + r * cos(endRad).toFloat()
        val ey = cx + r * sin(endRad).toFloat()
        if (lap >= 1) {
            c.drawCircle(ex, ey, width * 0.75f, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = alpha(Color.BLACK, 0.35f)
                maskFilter = android.graphics.BlurMaskFilter(width * 0.5f, android.graphics.BlurMaskFilter.Blur.NORMAL)
            })
        }
        // Anfang gerade (kein Halbkreis oben), nur das Ende abgerundet
        c.drawArc(rect, -90f, angle, false, Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = width
            strokeCap = Paint.Cap.BUTT
            shader = if (lap >= 1) {
                // weich aus der Farbe der alten Runde einblenden – kein harter Schnitt oben
                val prev = colors[(lap - 1) % colors.size].first
                val fade = min(0.12f, rem * 0.45f).coerceAtLeast(0.0005f)
                SweepGradient(cx, cx, intArrayOf(prev, a, b, b), floatArrayOf(0f, fade, rem.coerceIn(fade + 0.0005f, 1f), 1f)).also {
                    val m = android.graphics.Matrix()
                    m.setRotate(-90f, cx, cx)
                    it.setLocalMatrix(m)
                }
            } else {
                sweep(a, b, false, rem)
            }
        })
        c.drawCircle(ex, ey, width / 2f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = b })
        c.drawCircle(ex, ey, width * 0.9f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = alpha(b, 0.25f) })
        c.drawCircle(ex, ey, width * 0.36f, Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE })
    }
}
