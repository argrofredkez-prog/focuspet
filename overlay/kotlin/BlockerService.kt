package com.focuspet.focuspet

import android.accessibilityservice.AccessibilityService
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityWindowInfo

class BlockerService : AccessibilityService() {

    companion object {
        @Volatile var running = false
        @Volatile var blocking = false
        @Volatile var extra: Set<String> = emptySet() // apps permitidas (modo flexible)
        @Volatile var wantDnd = false // silenciar notificaciones mientras se bloquea
        @Volatile private var lastPkg: String? = null

        private fun syncDnd() {
            val ctx = instance?.applicationContext ?: return
            if (wantDnd && blocking) Dnd.enable(ctx) else Dnd.disable(ctx)
        }
        private var instance: BlockerService? = null
        private val handler = Handler(Looper.getMainLooper())
        private val resume = Runnable {
            blocking = true
            syncDnd()
            instance?.bringAppToFront()
        }
        // Llamadas de emergencia y teléfono siempre permitidos
        private val allowed = setOf(
            "com.android.systemui", "com.android.phone", "com.android.server.telecom",
            "com.google.android.dialer", "com.android.dialer", "com.samsung.android.dialer",
            "com.samsung.android.incallui", "com.android.incallui",
            // relojes/alarmas: nunca tapar una alarma
            "com.google.android.deskclock", "com.android.deskclock", "com.sec.android.app.clockpackage", "com.oneplus.deskclock"
        )

        // Guarda el estado: si el sistema reinicia la app o el servicio, el bloqueo y las apps permitidas se conservan
        fun save(ctx: Context) {
            ctx.getSharedPreferences("focuspet_native", Context.MODE_PRIVATE).edit()
                .putBoolean("bs_blocking", blocking)
                .putStringSet("bs_extra", extra)
                .putBoolean("bs_dnd", wantDnd)
                .apply()
        }

        private fun restore(ctx: Context) {
            if (blocking) return
            val p = ctx.getSharedPreferences("focuspet_native", Context.MODE_PRIVATE)
            if (p.getBoolean("bs_blocking", false) && System.currentTimeMillis() < p.getLong("sess_end", 0L)) {
                blocking = true
                extra = p.getStringSet("bs_extra", emptySet())?.toSet() ?: emptySet()
                wantDnd = p.getBoolean("bs_dnd", false)
            }
        }

        // Apaga la pantalla (bloqueo) 1,5 s después de empezar la sesión
        fun lock() {
            handler.postDelayed({ instance?.lockNow() }, 1500)
        }

        fun block(b: Boolean) {
            handler.removeCallbacks(resume)
            blocking = b
            syncDnd()
        }

        // La pausa se reactiva sola aunque la app esté en segundo plano
        fun pauseFor(ms: Long) {
            blocking = false
            syncDnd()
            handler.removeCallbacks(resume)
            handler.postDelayed(resume, ms)
        }
    }

    // Al enchufar el cargador: recupera el bloqueo si el sistema lo había perdido y, en estricto, vuelve a apagar la pantalla
    private val power = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            restore(applicationContext)
            if (blocking && extra.isEmpty()) handler.postDelayed({ lockNow() }, 2000)
        }
    }

    override fun onServiceConnected() {
        running = true
        instance = this
        restore(applicationContext)
        try { registerReceiver(power, IntentFilter(Intent.ACTION_POWER_CONNECTED)) } catch (e: Exception) { }
    }

    override fun onUnbind(intent: Intent?): Boolean {
        running = false; instance = null
        try { unregisterReceiver(power) } catch (e: Exception) { }
        return super.onUnbind(intent)
    }

    private val launchers: Set<String> by lazy {
        try {
            val home = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME)
            val l = packageManager.queryIntentActivities(home, 0).map { it.activityInfo.packageName }.toMutableSet()
            packageManager.resolveActivity(home, 0)?.activityInfo?.packageName?.let { l.add(it) }
            l.toSet()
        } catch (e: Exception) {
            emptySet()
        }
    }

    private fun isOk(pkg: String): Boolean {
        if (pkg == packageName || pkg in allowed || pkg.contains("inputmethod") ||
            pkg.contains("keyboard") || pkg.contains("honeyboard") || pkg.contains("swiftkey")) return true
        // pantallas de carga / pantalla de bloqueo del fabricante: no cuentan como otra app
        if (pkg.contains("charg") || pkg.contains("keyguard") || pkg.contains("aodservice") || pkg.contains("lockscreen")) return true
        val ex = extra
        if (ex.any { pkg == it || pkg.startsWith("$it.") }) return true
        // modo flexible: pantalla de inicio, avisos del sistema y servicios de Google
        if (ex.isEmpty()) return false
        if (pkg.contains("permissioncontroller")) return true
        // modo flexible: pantalla de inicio y multitarea (aunque Android no deje listar los launchers), avisos y servicios de Google
        return pkg in launchers || pkg == "android" || pkg.startsWith("com.google.android.gms") ||
            pkg.contains("launcher") || pkg.endsWith(".home") || pkg.contains(".home.") ||
            pkg == "com.google.android.googlequicksearchbox" || pkg.contains("recents")
    }

    // paquete de la ventana de app realmente activa (null si no se puede saber)
    private fun fgPkg(): String? {
        try {
            val ws = windows ?: return null
            var first: String? = null
            for (w in ws) {
                if (w.type != AccessibilityWindowInfo.TYPE_APPLICATION) continue
                val p = w.root?.packageName?.toString() ?: continue
                if (w.isActive || w.isFocused) return p
                if (first == null) first = p
            }
            return first
        } catch (e: Exception) {
            return null
        }
    }

    // modo flexible: una ventana pasajera (teclado, aviso, diálogo) no te echa: se comprueba la app que de verdad está delante
    private val recheck = Runnable {
        if (!blocking || extra.isEmpty()) return@Runnable
        val cur = fgPkg() ?: lastPkg
        if (cur != null && !isOk(cur)) bringAppToFront()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        val e = event ?: return
        if (e.eventType != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) return
        val pkg = e.packageName?.toString() ?: return
        lastPkg = pkg
        if (!blocking || isOk(pkg)) return
        if (extra.isEmpty()) {
            bringAppToFront() // estricto: al instante
            return
        }
        handler.removeCallbacks(recheck)
        handler.postDelayed(recheck, 1200)
    }

    fun lockNow() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            performGlobalAction(GLOBAL_ACTION_LOCK_SCREEN)
        }
    }

    fun bringAppToFront() {
        startActivity(
            Intent(this, MainActivity::class.java).addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP
            )
        )
    }

    override fun onInterrupt() {}
}
