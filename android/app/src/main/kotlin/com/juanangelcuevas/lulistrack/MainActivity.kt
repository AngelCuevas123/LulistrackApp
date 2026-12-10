package com.juanangelcuevas.lulistrack

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val hapticsChannel = "com.lulistrack/haptics"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, hapticsChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "vibrate") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                try {
                    val timings = call.argument<List<Number>>("timings")
                        ?.map { it.toLong() }?.toLongArray()
                    val amplitude = (call.argument<Int>("amplitude") ?: 180)
                        .coerceIn(1, 255)

                    if (timings == null || timings.isEmpty()) {
                        result.error("INVALID_PATTERN", "Patrón de vibración vacío", null)
                        return@setMethodCallHandler
                    }

                    val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val manager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager
                        manager.defaultVibrator
                    } else {
                        @Suppress("DEPRECATION")
                        getSystemService(Context.VIBRATOR_SERVICE) as Vibrator
                    }

                    if (!vibrator.hasVibrator()) {
                        result.error("NO_VIBRATOR", "El dispositivo no tiene vibrador", null)
                        return@setMethodCallHandler
                    }

                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        val amplitudes = LongArray(timings.size) { index ->
                            if (index % 2 == 0) 0L else amplitude.toLong()
                        }.map { it.toInt() }.toIntArray()
                        vibrator.vibrate(VibrationEffect.createWaveform(timings, amplitudes, -1))
                    } else {
                        @Suppress("DEPRECATION")
                        vibrator.vibrate(timings, -1)
                    }
                    result.success(true)
                } catch (error: Exception) {
                    result.error("VIBRATION_FAILED", error.message, null)
                }
            }
    }
}
