package com.focuspet.focuspet

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import org.json.JSONArray

// Avisos de cuidado: solo cuando una barra llega a 0 (se reprograman desde la app cada vez que cambia el estado)
object CareAlert {
    private fun pi(ctx: Context, i: Int, text: String): PendingIntent = PendingIntent.getBroadcast(
        ctx, 9000 + i, Intent(ctx, CareAlertReceiver::class.java).putExtra("text", text),
        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
    )

    fun schedule(ctx: Context, json: String) {
        val p = ctx.getSharedPreferences("focuspet_native", Context.MODE_PRIVATE)
        val am = ctx.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until p.getInt("ca_n", 0)) am.cancel(pi(ctx, i, ""))
        val arr = JSONArray(json)
        for (i in 0 until arr.length()) {
            val o = arr.getJSONObject(i)
            val at = o.getLong("at")
            if (at <= System.currentTimeMillis()) continue
            val x = pi(ctx, i, o.getString("text"))
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, x)
            else am.set(AlarmManager.RTC_WAKEUP, at, x)
        }
        p.edit().putInt("ca_n", arr.length()).apply()
    }

    fun fire(ctx: Context, text: String) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val b: Notification.Builder
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(NotificationChannel("care_alert", "Cuidados", NotificationManager.IMPORTANCE_HIGH))
            b = Notification.Builder(ctx, "care_alert")
        } else {
            b = Notification.Builder(ctx)
        }
        val launch = ctx.packageManager.getLaunchIntentForPackage(ctx.packageName)
        if (launch != null) {
            b.setContentIntent(PendingIntent.getActivity(ctx, 9100, launch, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        }
        val n = b.setSmallIcon(ctx.applicationInfo.icon).setContentTitle("⚠️ Tu animal te necesita")
            .setContentText(text).setStyle(Notification.BigTextStyle().bigText(text))
            .setAutoCancel(true).build()
        nm.notify(9100 + (System.currentTimeMillis() % 800).toInt(), n)
    }
}

class CareAlertReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent?) {
        try { CareAlert.fire(context.applicationContext, intent?.getStringExtra("text") ?: "") } catch (e: Throwable) { }
    }
}
