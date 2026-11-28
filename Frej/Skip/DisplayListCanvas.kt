// Draws what the Android stand-in for SwiftUI's Canvas (Frej/AndroidCanvas.swift) recorded.
//
// Skip copies this file into the Frej module's Gradle project (package frej.module);
// DisplayListComposer in AndroidCanvas.swift calls DisplayListCanvas from its #if SKIP block.
//
// The display list is little-endian 32-bit floats, in points. The opcodes must match AndroidCanvas.swift.
package frej.module

import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.SweepGradient
import android.graphics.Typeface
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.geometry.Rect
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.PathFillType
import androidx.compose.ui.graphics.ShaderBrush
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Fill
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.graphics.toArgb
import java.nio.ByteBuffer
import java.nio.ByteOrder

private const val PATH_MOVE = 0
private const val PATH_LINE = 1
private const val PATH_QUAD_CURVE = 2
private const val PATH_CURVE = 3
private const val PATH_CLOSE = 4
private const val PATH_ELLIPSE = 5
private const val PATH_ARC = 6

private const val DRAW_FILL = 10
private const val DRAW_STROKE = 11
private const val DRAW_TEXT = 12

private const val SHADING_COLOR = 0
private const val SHADING_CONIC_GRADIENT = 1

@Composable
fun DisplayListCanvas(commands: ByteArray, modifier: Modifier = Modifier) {
    val floats = remember(commands) {
        val buffer = ByteBuffer.wrap(commands).order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer()
        FloatArray(buffer.remaining()).also { buffer.get(it) }
    }
    Canvas(modifier = modifier.fillMaxSize()) {
        DisplayListReader(floats, density).draw(this)
    }
}

private class DisplayListReader(val f: FloatArray, val scale: Float) {
    var i = 0

    fun next(): Float = f[i++]
    fun nextInt(): Int = f[i++].toInt()
    fun nextPoints(): Float = f[i++] * scale

    fun draw(scope: DrawScope) {
        while (i < f.size) {
            when (nextInt()) {
                DRAW_FILL -> {
                    val evenOdd = nextInt() != 0
                    val brush = shading()
                    val path = path()
                    path.fillType = if (evenOdd) PathFillType.EvenOdd else PathFillType.NonZero
                    scope.drawPath(path, brush, style = Fill)
                }
                DRAW_STROKE -> {
                    val brush = shading()
                    val width = nextPoints()
                    val cap = when (nextInt()) { 1 -> StrokeCap.Round; 2 -> StrokeCap.Square; else -> StrokeCap.Butt }
                    val join = when (nextInt()) { 1 -> StrokeJoin.Round; 2 -> StrokeJoin.Bevel; else -> StrokeJoin.Miter }
                    val miter = next()
                    val dash = FloatArray(nextInt()) { nextPoints() }
                    val dashPhase = nextPoints()
                    // Android wants on and off lengths in pairs, CoreGraphics repeats an odd pattern
                    val intervals = if (dash.size % 2 == 1) dash + dash else dash
                    val effect = if (intervals.isEmpty()) null else PathEffect.dashPathEffect(intervals, dashPhase)
                    val path = path()
                    scope.drawPath(path, brush, style = Stroke(width = width, miter = miter, cap = cap, join = join, pathEffect = effect))
                }
                DRAW_TEXT -> {
                    val x = nextPoints()
                    val y = nextPoints()
                    val size = nextPoints()
                    val color = color()
                    val text = String(CharArray(nextInt()) { nextInt().toChar() })
                    val paint = Paint().apply {
                        isAntiAlias = true
                        textSize = size
                        textAlign = Paint.Align.CENTER
                        typeface = Typeface.DEFAULT
                        this.color = color.toArgb()
                    }
                    val metrics = paint.fontMetrics
                    scope.drawIntoCanvas { it.nativeCanvas.drawText(text, x, y - (metrics.ascent + metrics.descent) / 2, paint) }
                }
                else -> return
            }
        }
    }

    fun color(): Color {
        val r = next(); val g = next(); val b = next(); val a = next()
        return Color(r.coerceIn(0f, 1f), g.coerceIn(0f, 1f), b.coerceIn(0f, 1f), a.coerceIn(0f, 1f))
    }

    fun shading(): Brush {
        return when (nextInt()) {
            SHADING_CONIC_GRADIENT -> {
                val cx = nextPoints()
                val cy = nextPoints()
                val angle = next()
                val count = nextInt()
                val colors = IntArray(count)
                val positions = FloatArray(count)
                for (n in 0 until count) {
                    colors[n] = color().toArgb()
                    positions[n] = next().coerceIn(0f, 1f)
                }
                val shader = SweepGradient(cx, cy, colors, positions)
                shader.setLocalMatrix(Matrix().apply { setRotate(angle, cx, cy) })
                ShaderBrush(shader)
            }
            else -> SolidColor(color())
        }
    }

    fun path(): Path {
        val end = i + nextInt() + 1
        val path = Path()
        while (i < end) {
            when (nextInt()) {
                PATH_MOVE -> path.moveTo(nextPoints(), nextPoints())
                PATH_LINE -> path.lineTo(nextPoints(), nextPoints())
                PATH_QUAD_CURVE -> path.quadraticTo(nextPoints(), nextPoints(), nextPoints(), nextPoints())
                PATH_CURVE -> path.cubicTo(nextPoints(), nextPoints(), nextPoints(), nextPoints(), nextPoints(), nextPoints())
                PATH_CLOSE -> path.close()
                PATH_ELLIPSE -> {
                    val x = nextPoints(); val y = nextPoints(); val w = nextPoints(); val h = nextPoints()
                    path.addOval(Rect(x, y, x + w, y + h))
                }
                PATH_ARC -> {
                    val cx = nextPoints(); val cy = nextPoints(); val r = nextPoints()
                    val start = next(); val sweep = next()
                    path.arcTo(Rect(cx - r, cy - r, cx + r, cy + r), start, sweep, false)
                }
            }
        }
        return path
    }
}
