package com.example.azanlu

import android.app.*
import android.content.Intent
import android.media.MediaPlayer
import android.os.Build
import android.os.IBinder
const val ACTION_STOP = "STOP_AZAN"
class AzanService : Service() {


    private lateinit var player: MediaPlayer

    override fun onCreate() {
    super.onCreate()

    if (Build.VERSION.SDK_INT >= 26) {
        val channel = NotificationChannel(
            "azan_channel",
            "Azan",
            NotificationManager.IMPORTANCE_HIGH
        )
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(channel)
    }

    player = MediaPlayer.create(this, R.raw.azan)
    player.setOnCompletionListener {
        stopSelf()
    }
}


    override fun onDestroy() {
        if (::player.isInitialized) {
            player.stop()
            player.release()
        }
        super.onDestroy()
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {

    if (intent?.action == ACTION_STOP) {
        stopSelf()
        return START_NOT_STICKY
    }

    val prayer = intent?.getStringExtra("prayer") ?: "الصلاة"

    val stopIntent = Intent(this, AzanReceiver::class.java).apply {
        action = ACTION_STOP
    }

    val stopPendingIntent = PendingIntent.getBroadcast(
        this,
        0,
        stopIntent,
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    val notification = Notification.Builder(this, "azan_channel")
        .setContentTitle("الأذان – $prayer")
        .setContentText("حان وقت صلاة $prayer")
        .setSmallIcon(R.mipmap.ic_launcher)
        .addAction(
            Notification.Action.Builder(
                null,
                "إيقاف",
                stopPendingIntent
            ).build()
        )
        .setOngoing(true)
        .build()

    startForeground(1, notification)

    if (!player.isPlaying) {
        player.start()
    }

    return START_STICKY
}


}
