package com.example.azanlu

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

class AzanReceiver : BroadcastReceiver() {

    override fun onReceive(context: Context, intent: Intent) {

    // ❌ STOP von Notification
    if (intent.action == ACTION_STOP) {
        val stopIntent = Intent(context, AzanService::class.java)
        stopIntent.action = ACTION_STOP
        context.startService(stopIntent)
        return
    }

    // ▶️ NORMALER AZAN-START
    val prayer = intent.getStringExtra("prayer") ?: "Gebet"

    val serviceIntent = Intent(context, AzanService::class.java).apply {
        putExtra("prayer", prayer)
    }


    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
        context.startForegroundService(serviceIntent)
    } else {
        context.startService(serviceIntent)
    }
}

}
