package io.github.cokeandrice.mir2c.demo

import android.os.Build
import android.os.Process
import android.widget.Button
import android.widget.TextView
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import io.github.cokeandrice.mir2c.FixedGeo
import java.util.Random
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class FixedGeoTest {
    @Test fun loadsNativeCodeAndRunsEveryCase() {
        assertTrue(Process.is64Bit())
        assertTrue(FixedGeo.abi() in setOf("arm64-v8a", "x86_64"))
        assertEquals(Build.SUPPORTED_64_BIT_ABIS.first(), FixedGeo.abi())
        val cases = checks()
        assertEquals(8, cases.size)
        cases.forEach { assertEquals(it.name, it.expected, it.actual) }
    }

    @Test fun checksArrayAndIntegerBoundaries() {
        assertEquals(-1, FixedGeo.nearestIndex(0, 0, null))
        assertEquals(-1, FixedGeo.nearestIndex(Long.MIN_VALUE, 0, longArrayOf(0, 0)))
        assertEquals(-1, FixedGeo.nearestIndex(0, 0, longArrayOf(Long.MAX_VALUE, 0)))
        val full = LongArray(64) { 10L }
        full[62] = 0
        full[63] = 0
        assertEquals(31, FixedGeo.nearestIndex(0, 0, full))
        assertEquals(0, FixedGeo.nearestIndex(0, 0, longArrayOf(4, 6)))
    }

    @Test fun agreesWithKotlinForEverySupportedLength() {
        val random = Random(42)
        fun coordinate() = random.nextInt(360000001).toLong() - 180000000
        for (size in 1..32) repeat(8) {
            val x = coordinate()
            val y = coordinate()
            val xy = LongArray(2 * size) { coordinate() }
            val expected = (0 until size).minBy { index ->
                val dx = x - xy[2 * index]
                val dy = y - xy[2 * index + 1]
                dx * dx + dy * dy
            }
            assertEquals("path of length $size", expected, FixedGeo.nearestIndex(x, y, xy))
        }
    }

    @Test fun appDisplaysResultOnLaunchAndRerun() {
        ActivityScenario.launch(MainActivity::class.java).use { scenario ->
            scenario.onActivity { activity ->
                val screen = activity.window.decorView
                fun assertPassed() {
                    assertEquals("PASS   8 / 8", screen.findViewWithTag<TextView>("result").text.toString())
                }
                assertPassed()
                screen.findViewWithTag<TextView>("result").text = "Waiting for a new result"
                assertTrue(screen.findViewWithTag<Button>("rerun").performClick())
                assertPassed()
            }
        }
    }
}
