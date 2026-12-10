package com.juanangelcuevas.lulistrack

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import com.openwakeword.OpenWakeWord
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    private val hapticsChannel = "com.lulistrack/haptics"
    private val wakeWordChannelName = "com.lulistrack/wake_word"
    private val microphoneRequestCode = 7017

    private lateinit var wakeWordChannel: MethodChannel
    private var wakeWordDetector: OpenWakeWord? = null
    private var wakeWordListening = false
    private var pendingWakeWordStart: MethodChannel.Result? = null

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
                        val amplitudes = IntArray(timings.size) { index ->
                            if (index % 2 == 0) 0 else amplitude
                        }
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

        wakeWordChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            wakeWordChannelName
        )
        wakeWordChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> startWakeWordDetection(result)
                "stop" -> {
                    stopWakeWordDetection()
                    result.success(true)
                }
                "dispose" -> {
                    releaseWakeWordDetection()
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startWakeWordDetection(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            result.error("UNSUPPORTED_ANDROID", "Oye, Luli requiere Android 8.0 o superior.", null)
            return
        }

        if (wakeWordListening) {
            result.success(true)
            return
        }

        if (ContextCompat.checkSelfPermission(this, Manifest.permission.RECORD_AUDIO)
            != PackageManager.PERMISSION_GRANTED
        ) {
            pendingWakeWordStart = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.RECORD_AUDIO),
                microphoneRequestCode
            )
            return
        }

        try {
            // The custom classifier is intentionally not committed to the repository.
            assets.open("oye_luli.onnx").use { }
        } catch (error: Exception) {
            result.error(
                "WAKE_WORD_MODEL_MISSING",
                "Falta android/app/src/main/assets/oye_luli.onnx (modelo ONNX personalizado de Oye, Luli).",
                null
            )
            return
        }

        try {
            if (wakeWordDetector == null) {
                wakeWordDetector = OpenWakeWord.Builder(this)
                    .setModelAsset("oye_luli.onnx")
                    .setThreshold(0.65f)
                    .setDebounceMs(2500L)
                    .build()
            }

            wakeWordDetector?.start { score ->
                wakeWordChannel.invokeMethod("detected", score.toDouble())
            }
            wakeWordListening = true
            result.success(true)
        } catch (error: Exception) {
            wakeWordListening = false
            result.error("WAKE_WORD_START_FAILED", error.message, null)
        }
    }

    private fun stopWakeWordDetection() {
        if (!wakeWordListening) return
        try {
            wakeWordDetector?.stop()
        } catch (_: Exception) {
            // The next start attempt can recreate the listener if needed.
        } finally {
            wakeWordListening = false
        }
    }

    private fun releaseWakeWordDetection() {
        stopWakeWordDetection()
        try {
            wakeWordDetector?.release()
        } catch (_: Exception) {
            // Release is best-effort during Flutter engine teardown.
        } finally {
            wakeWordDetector = null
        }
    }

    @Deprecated("Deprecated in Android")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != microphoneRequestCode) return

        val pendingResult = pendingWakeWordStart ?: return
        pendingWakeWordStart = null

        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            startWakeWordDetection(pendingResult)
        } else {
            pendingResult.error(
                "MICROPHONE_PERMISSION_DENIED",
                "Se necesita permiso de micrófono para detectar Oye, Luli.",
                null
            )
        }
    }

    override fun onDestroy() {
        releaseWakeWordDetection()
        super.onDestroy()
    }
}
