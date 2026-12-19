package ve.valorave.app.core

import android.content.SharedPreferences

// ─── Doubles en SharedPreferences (putDouble nativo es API 33+) ─────────────

fun SharedPreferences.getDoubleOr(key: String, def: Double): Double =
    getString(key, null)?.toDoubleOrNull() ?: def

fun SharedPreferences.Editor.putDoubleOr(key: String, v: Double): SharedPreferences.Editor =
    putString(key, v.toString())
