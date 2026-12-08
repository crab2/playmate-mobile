package com.example.origin_club

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import kotlin.math.abs
import kotlin.math.atan2
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    private var gyroStreamHandler: BackdropGyroStreamHandler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val handler = BackdropGyroStreamHandler(applicationContext)
        gyroStreamHandler = handler
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            GYRO_CHANNEL_NAME,
        ).setStreamHandler(handler)
    }

    override fun onDestroy() {
        gyroStreamHandler?.stop()
        gyroStreamHandler = null
        super.onDestroy()
    }

    companion object {
        private const val GYRO_CHANNEL_NAME = "origin_club/backdrop_gyro"
    }
}

private class BackdropGyroStreamHandler(
    private val context: Context,
) : EventChannel.StreamHandler, SensorEventListener {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var sensorManager: SensorManager? = null
    private var eventSink: EventChannel.EventSink? = null

    private val rotationMatrix = FloatArray(9)
    private val orientationAngles = FloatArray(3)

    private var hasBaseline = false
    private var baselinePitch = 0.0
    private var baselineRoll = 0.0
    private var smoothedTiltX = 0.0
    private var smoothedTiltY = 0.0
    private var smoothedRateX = 0.0
    private var smoothedRateY = 0.0
    private var lastEmitMs = 0L

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        stop()
        eventSink = events ?: return
        val manager = context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        sensorManager = manager
        resetState()

        val orientationSensor =
            manager.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR)
                ?: manager.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
                ?: manager.getDefaultSensor(Sensor.TYPE_GRAVITY)
                ?: manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)

        val gyroSensor = manager.getDefaultSensor(Sensor.TYPE_GYROSCOPE)

        orientationSensor?.let {
            manager.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
        gyroSensor?.let {
            manager.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME)
        }
    }

    override fun onCancel(arguments: Any?) {
        stop()
    }

    fun stop() {
        sensorManager?.unregisterListener(this)
        sensorManager = null
        eventSink = null
    }

    private fun resetState() {
        hasBaseline = false
        baselinePitch = 0.0
        baselineRoll = 0.0
        smoothedTiltX = 0.0
        smoothedTiltY = 0.0
        smoothedRateX = 0.0
        smoothedRateY = 0.0
        lastEmitMs = 0L
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onSensorChanged(event: SensorEvent) {
        val sink = eventSink ?: return
        when (event.sensor.type) {
            Sensor.TYPE_GAME_ROTATION_VECTOR,
            Sensor.TYPE_ROTATION_VECTOR -> {
                SensorManager.getRotationMatrixFromVector(rotationMatrix, event.values)
                SensorManager.getOrientation(rotationMatrix, orientationAngles)
                // orientationAngles[1] = pitch (x-axis), orientationAngles[2] = roll (y-axis)
                updateTiltFromAngles(
                    pitch = orientationAngles[1].toDouble(),
                    roll = orientationAngles[2].toDouble(),
                )
            }

            Sensor.TYPE_GRAVITY,
            Sensor.TYPE_ACCELEROMETER -> {
                val ax = event.values[0].toDouble()
                val ay = event.values[1].toDouble()
                val az = event.values[2].toDouble()
                val pitch = atan2(ay, sqrt(ax * ax + az * az))
                val roll = atan2(-ax, sqrt(ay * ay + az * az))
                updateTiltFromAngles(pitch = pitch, roll = roll)
            }

            Sensor.TYPE_GYROSCOPE -> {
                val wx = event.values[0].toDouble().coerceIn(-6.0, 6.0)
                val wy = event.values[1].toDouble().coerceIn(-6.0, 6.0)
                smoothedRateX += (wy - smoothedRateX) * 0.35
                smoothedRateY += (wx - smoothedRateY) * 0.35
            }

            else -> return
        }

        val now = SystemClock.elapsedRealtime()
        if (now - lastEmitMs < EMIT_INTERVAL_MS) return
        lastEmitMs = now

        val payload = doubleArrayOf(
            smoothedTiltX.coerceIn(-1.0, 1.0),
            smoothedTiltY.coerceIn(-1.0, 1.0),
            (smoothedRateX / 2.6).coerceIn(-1.0, 1.0),
            (smoothedRateY / 2.6).coerceIn(-1.0, 1.0),
        )
        // Gently decay angular velocity so wave ripples subside naturally at rest.
        smoothedRateX *= 0.84
        smoothedRateY *= 0.84

        mainHandler.post {
            if (eventSink === sink) {
                sink.success(payload)
            }
        }
    }

    private fun updateTiltFromAngles(pitch: Double, roll: Double) {
        if (!hasBaseline) {
            baselinePitch = pitch
            baselineRoll = roll
            hasBaseline = true
            return
        }
        // Slow auto-recentering keeps comfortable holding postures centered.
        baselinePitch += (pitch - baselinePitch) * 0.015
        baselineRoll += (roll - baselineRoll) * 0.015

        val relRoll = ((roll - baselineRoll) / MAX_TILT_RAD).coerceIn(-1.0, 1.0)
        val relPitch = ((pitch - baselinePitch) / MAX_TILT_RAD).coerceIn(-1.0, 1.0)

        val deltaX = relRoll - smoothedTiltX
        val deltaY = relPitch - smoothedTiltY
        smoothedTiltX += deltaX * 0.22
        smoothedTiltY += deltaY * 0.22

        // Synthesize mild rate when hardware lacks a dedicated gyroscope sensor.
        if (abs(smoothedRateX) < 0.02 && abs(deltaX) > 0.002) {
            smoothedRateX += deltaX * 1.4
        }
        if (abs(smoothedRateY) < 0.02 && abs(deltaY) > 0.002) {
            smoothedRateY += deltaY * 1.4
        }
    }

    companion object {
        private const val EMIT_INTERVAL_MS = 20L
        private const val MAX_TILT_RAD = 0.55 // ~31.5 degrees full deflection
    }
}

