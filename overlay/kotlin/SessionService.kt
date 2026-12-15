package com.focuspet.focuspet

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper

// Servicio en primer plano mientras dura la sesión: evita que el sistema cierre la app
// (sobre todo con el móvil quieto o cargando) y así el bloqueo no se pierde.
class SessionService : Service() {
    private val handler = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val nm = getSystemService(NOTIFICATION_SERVICE) as NotificationManager
        val open = PendingIntent.getActivity(this, 12, Intent(this, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
        val b: Notification.Builder
        if (Build.VERSION.SDK_INT >= 26) {
            nm.createNotificationChannel(NotificationChannel("sesion", "Sesión en curso", NotificationManager.IMPORTANCE_LOW))
            b = Notification.Builder(this, "sesion")
        } else {
            b = Notification.Builder(this)
        }
        b.setSmallIcon(applicationInfo.icon).setContentTitle("🔒 FOCUS PET! · sesión en curso")
            .setContentText("Mantén el enfoque").setContentIntent(open).setOngoing(true)
        try {
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(40, b.build(), ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE)
            } else {
                startForeground(40, b.build())
            }
        } catch (e: Exception) {
        }
        // seguridad: se detiene sola pasadas 14 h
        handler.removeCallbacksAndMessages(null)
        handler.postDelayed({ stopSelf() }, 14L * 3600 * 1000)
        return START_STICKY
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        super.onDestroy()
    }
}
