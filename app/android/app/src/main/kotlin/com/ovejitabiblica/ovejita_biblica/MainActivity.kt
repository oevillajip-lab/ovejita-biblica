package com.ovejitabiblica.ovejita_biblica

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // Vibración de los juegos con el vibrador del teléfono (la «respuesta
    // táctil» del sistema no vibra en muchos teléfonos si está apagada).
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ovi/vibrar")
            .setMethodCallHandler { call, result ->
                if (call.method != "vibrar") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val tiempos = (call.argument<List<Int>>("tiempos") ?: listOf(30)).map { it.toLong() }
                val fuerzas = call.argument<List<Int>>("fuerzas") ?: listOf(120)
                result.success(vibrar(tiempos, fuerzas))
            }
    }

    private fun vibrador(): Vibrator? =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }

    /** [tiempos]: vibra, pausa, vibra… (ms). [fuerzas]: 1 a 255 por tramo. */
    private fun vibrar(tiempos: List<Long>, fuerzas: List<Int>): Boolean {
        val v = vibrador() ?: return false
        if (!v.hasVibrator()) return false
        // El patrón empieza con una pausa de 0 ms.
        val patron = longArrayOf(0L) + tiempos.toLongArray()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val amplitudes = IntArray(patron.size) { i ->
                if (i % 2 == 1) fuerzas.getOrElse(i / 2) { 120 }.coerceIn(1, 255) else 0
            }
            v.vibrate(VibrationEffect.createWaveform(patron, amplitudes, -1))
        } else {
            @Suppress("DEPRECATION")
            v.vibrate(patron, -1)
        }
        return true
    }
}
