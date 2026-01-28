package com.example.azanlu

import android.app.AlarmManager
import android.app.PendingIntent
import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "azan_channel")
            .setMethodCallHandler { call, result ->
                when (call.method) {

                    // ▶️ TEST-BUTTON
                    "playAzan" -> {
                        val intent = Intent(this, AzanService::class.java)
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }
                        result.success(null)
                    }

                    // ⏰ AUTOMATISCH
                    "setAzanAlarm" -> {
                        val timestamp = call.argument<Long>("timestamp")!!
                        setAzanAlarm(timestamp)
                        result.success(null)
                    }

                    // ❌ STOP
                    "stopAzan" -> {
                        stopAzan()
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun setAzanAlarm(timestamp: Long) {
        val alarmManager = getSystemService(ALARM_SERVICE) as AlarmManager

        val intent = Intent(this, AzanReceiver::class.java)
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            timestamp.toInt(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        alarmManager.setExactAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            timestamp,
            pendingIntent
        )
    }

    private fun stopAzan() {
        val intent = Intent(this, AzanService::class.java)
        intent.action = ACTION_STOP
        startService(intent)
    }
}
