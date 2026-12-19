package io.github.cokeandrice.mir2c.demo

import io.github.cokeandrice.mir2c.FixedGeo

import android.app.Activity
import android.os.Build
import android.os.Bundle
import android.graphics.Color
import android.graphics.Typeface
import android.view.Gravity
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

class MainActivity : Activity() {
    override fun onCreate(state: Bundle?) {
        super.onCreate(state)
        val screen = ScrollView(this)
        screen.setBackgroundColor(Color.rgb(12, 28, 34))
        val body = LinearLayout(this)
        body.orientation = LinearLayout.VERTICAL
        screen.addView(body)
        setContentView(screen)
        fun dp(n: Int) = (resources.displayMetrics.density * n).toInt()
        body.setPadding(dp(22), dp(36), dp(22), dp(40))
        screen.setOnApplyWindowInsetsListener { _, insets ->
            @Suppress("DEPRECATION")
            body.setPadding(dp(22) + insets.systemWindowInsetLeft, dp(24) + insets.systemWindowInsetTop,
                dp(22) + insets.systemWindowInsetRight, dp(32) + insets.systemWindowInsetBottom)
            insets
        }
        val mint = Color.rgb(135, 235, 190)
        val red = Color.rgb(255, 154, 141)
        val muted = Color.rgb(186, 206, 211)
        fun label(value: String, size: Float, color: Int, bold: Boolean = false): TextView {
            val item = TextView(this)
            item.text = value
            item.textSize = size
            item.setTextColor(color)
            if (bold) item.setTypeface(Typeface.DEFAULT, Typeface.BOLD)
            item.setPadding(0, dp(5), 0, dp(5))
            body.addView(item)
            return item
        }
        fun runChecks() {
            body.removeAllViews()
            label("RATTLE MIR  /  C11     •     FIXED GEO", 13f, mint, true)
            label("Android JNI test", 29f, Color.WHITE, true)
            label("Kotlin → JNI → libfixed_geo.so", 16f, muted)
            label("${Build.MANUFACTURER} ${Build.MODEL}  ·  Android ${Build.VERSION.RELEASE}", 14f, muted)
            try {
                val arch = FixedGeo.abi()
                val tests = checks()
                val passed = tests.count { it.passed }
                val success = arch in setOf("arm64-v8a", "x86_64") && android.os.Process.is64Bit() &&
                    tests.size == 8 && passed == tests.size
                val status = label(if (success) "PASS   $passed / 8" else "FAIL   $passed / 8",
                    30f, if (success) mint else red, true)
                status.tag = "result"
                label("$arch   ·   ${if (android.os.Process.is64Bit()) "64" else "32"}-bit process", 15f, muted)
                for (test in tests) {
                    val row = label((if (test.passed) "✓   " else "×   ") + test.name, 16f,
                        if (test.passed) Color.WHITE else red)
                    row.setPadding(0, dp(9), 0, dp(9))
                    if (!test.passed) label("Expected ${test.expected}, returned ${test.actual}", 14f, red)
                }
            } catch (error: LinkageError) {
                label("FAIL   Native library loading", 21f, red, true)
                label(error.message ?: "Linkage error", 14f, muted)
            }
            val retry = Button(this)
            retry.tag = "rerun"
            retry.text = "Run checks again"
            retry.gravity = Gravity.CENTER
            retry.isAllCaps = false
            retry.backgroundTintList = android.content.res.ColorStateList.valueOf(mint)
            retry.setTextColor(Color.rgb(12, 28, 34))
            retry.setOnClickListener { runChecks() }
            body.addView(retry)
            label("Runs locally using fixed coordinates. No location or network access.", 14f, muted)
        }
        runChecks()
    }
}
