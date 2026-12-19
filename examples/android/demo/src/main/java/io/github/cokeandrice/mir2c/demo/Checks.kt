package io.github.cokeandrice.mir2c.demo

import io.github.cokeandrice.mir2c.FixedGeo

data class Trial(val name: String, val expected: Int, val actual: Int) {
    val passed get() = actual == expected
}

fun checks(): List<Trial> {
    val path = longArrayOf(0, 0, 1000, 500, 2500, 2000, 4000, 3000)
    return listOf(
        Trial("Nearest of four points", 2, FixedGeo.nearestIndex(2400, 1900, path)),
        Trial("First point wins a tie", 1, FixedGeo.nearestIndex(0, 0, longArrayOf(9, 0, -1, 0, 0, 1))),
        Trial("Coordinate limits", 1, FixedGeo.nearestIndex(180000000, 180000000,
            longArrayOf(-180000000, -180000000, 179999999, 180000000))),
        Trial("Empty path rejected", -1, FixedGeo.nearestIndex(0, 0, longArrayOf())),
        Trial("Incomplete point rejected", -1, FixedGeo.nearestIndex(0, 0, longArrayOf(1, 2, 3))),
        Trial("Invalid query rejected", -1, FixedGeo.nearestIndex(180000001, 0, path)),
        Trial("Invalid path rejected", -1, FixedGeo.nearestIndex(0, 0, longArrayOf(0, 0, 0, -180000001))),
        Trial("Over 32 points rejected", -1, FixedGeo.nearestIndex(0, 0, LongArray(66)))
    )
}
