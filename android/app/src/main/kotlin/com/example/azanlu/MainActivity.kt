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
                        val id = call.argument<Int>("id")!!
                        val timestamp = call.argument<Long>("timestamp")!!
                        val prayer = call.argument<String>("prayer")!!
                        setAzanAlarm(id, timestamp, prayer)
                        result.success(null)
                    }

                    // ❌ STOP
                    "stopAzan" -> {
                        stopAzan()
                        result.success(null)
                    }
                    "cancelAzanAlarm" -> {
                        val id = call.argument<Int>("id")!!
                        cancelAzanAlarm(id)
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }
    }

    private fun setAzanAlarm(id: Int, timestamp: Long, prayer: String) {
        val alarmManager = getSystemService(ALARM_SERVICE) as AlarmManager

        val intent = Intent(this, AzanReceiver::class.java).apply {
            putExtra("prayer", prayer)
        }

        val pendingIntent = PendingIntent.getBroadcast(
            this,
            id, // ✅ FESTE ID
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        alarmManager.setExactAndAllowWhileIdle(
            AlarmManager.RTC_WAKEUP,
            timestamp,
            pendingIntent
        )
    }
    private fun cancelAzanAlarm(id: Int) {
    val alarmManager = getSystemService(ALARM_SERVICE) as AlarmManager

    val intent = Intent(this, AzanReceiver::class.java)
    val pendingIntent = PendingIntent.getBroadcast(
        this,
        id,
        intent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    alarmManager.cancel(pendingIntent)
}


    private fun stopAzan() {
        val intent = Intent(this, AzanService::class.java)
        intent.action = ACTION_STOP
        startService(intent)
    }
}
