package uz.sanalar.app

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.app.ActivityManager
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PixelFormat
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.Looper
import android.os.PowerManager
import android.os.Process
import android.view.Gravity
import android.view.View
import android.view.WindowManager
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo
import android.widget.Toast
import java.util.Locale
import kotlin.math.abs

class BlkService : AccessibilityService() {
    companion object {
        @JvmField
        var INST: BlkService? = null

        @JvmStatic
        fun floatRefresh() {
            val s = INST ?: return
            s.hd.post {
                try {
                    s.fb?.refresh()
                } catch (_: Throwable) {
                }
            }
        }

        @JvmStatic
        fun lock(): Int {
            val s = INST ?: return 0
            if (Build.VERSION.SDK_INT < 28) return -1
            return try {
                if (s.performGlobalAction(GLOBAL_ACTION_LOCK_SCREEN)) 1 else 0
            } catch (_: Exception) {
                0
            }
        }

        @JvmStatic
        fun recents(): Int {
            val s = INST ?: return 0
            return try {
                if (s.performGlobalAction(GLOBAL_ACTION_RECENTS)) 1 else 0
            } catch (_: Exception) {
                0
            }
        }

        private val NB = arrayOf(
            "vpn", "private dns", "dns", "xususiy dns", "shaxsiy dns",
            "vpn va dns", "частный dns", "özel dns", "ozel dns"
        )
        private val DT = arrayOf(
            "date & time", "date and time", "date&time", "sana va vaqt", "sana & vaqt", "sana, vaqt",
            "дата и время", "tarih ve saat", "tarih & saat"
        )
        private val RC_LOCKED = arrayOf("lock", "locked", "qulf", "qulflangan", "mahkam", "mahkamlangan", "pin", "pinned", "заблок", "закреп", "锁", "鎖")
        private val RC_UNLOCK = arrayOf("unlock", "unpin", "qulfdan", "qulfni ochish", "qulfni olib", "mahkamlashni", "разблок", "снять", "откреп", "解锁", "取消锁定")
        private val SHORTS = arrayOf(
            arrayOf("com.google.android.youtube", "reel_player_page_container", "reel_recycler", "shorts_player_container"),
            arrayOf("com.instagram.android", "clips_viewer", "reel_viewer"),
            arrayOf("com.facebook.katana", "reel_viewer", "reels_viewer"),
            arrayOf("com.facebook.lite", "reel_viewer", "reels_viewer"),
            arrayOf("com.snapchat.android", "spotlight_feed", "spotlight_page")
        )
        private val SITES = arrayOf(
            arrayOf("com.google.android.youtube", "youtube.com", "youtu.be"),
            arrayOf("com.instagram.android", "instagram.com"),
            arrayOf("com.facebook.katana", "facebook.com", "fb.com", "fb.watch"),
            arrayOf("com.facebook.lite", "facebook.com", "fb.com", "fb.watch"),
            arrayOf("com.zhiliaoapp.musically", "tiktok.com"),
            arrayOf("com.ss.android.ugc.trill", "tiktok.com"),
            arrayOf("com.twitter.android", "x.com", "twitter.com"),
            arrayOf("com.snapchat.android", "snapchat.com"),
            arrayOf("com.reddit.frontpage", "reddit.com"),
            arrayOf("com.netflix.mediaclient", "netflix.com"),
            arrayOf("tv.twitch.android.app", "twitch.tv"),
            arrayOf("org.telegram.messenger", "web.telegram.org")
        )
        private val BROWSERS = arrayOf(
            "com.chrome.dev", "com.chrome.canary", "com.sec.android.app.sbrowser.beta",
            "org.mozilla.firefox_beta", "org.mozilla.focus", "org.mozilla.klar", "com.brave.browser_beta",
            "com.brave.browser_nightly", "com.microsoft.emmx.beta", "com.yandex.browser", "com.UCMobile.intl",
            "com.uc.browser.en", "mark.via.gp", "mark.via", "com.mi.globalbrowser", "com.android.browser",
            "com.huawei.browser", "com.ecosia.android", "com.opera.gx", "com.opera.touch",
            "org.torproject.torbrowser", "org.bromite.bromite", "acr.browser.lightning", "com.cloudmosa.puffinFree",
            "org.chromium.chrome", "com.google.android.apps.chrome", "com.stoutner.privacybrowser.standard",
            "com.android.chrome", "com.chrome.beta", "com.sec.android.app.sbrowser", "org.mozilla.firefox",
            "org.mozilla.fenix", "com.microsoft.emmx", "com.brave.browser", "com.opera.browser",
            "com.opera.mini.native", "com.vivaldi.browser", "com.duckduckgo.mobile.android", "com.kiwibrowser.browser"
        )

        private fun menuUninstallText(a: CharSequence?): Boolean {
            if (a == null || a.length > 40) return false
            val x = a.toString().lowercase(Locale.ROOT)
            return x.contains("uninstall") || x.contains("\u0443\u0434\u0430\u043b\u0438\u0442\u044c") ||
                x.contains("o'chir") || x.contains("o\u2019chir") || x.contains("o\u2018chir") ||
                x.contains("o\u02BBchir") || x.contains("kald\u0131r")
        }

        private fun dtTitle(x: String): Boolean {
            if (DT.any { x == it } || NB.any { x == it }) return true
            return x.contains("madeena bloklash") || x.contains("muslim lifestyle bloklash")
        }

        private fun rcHasWord(x: String, w: String): Boolean {
            if (w.isNotEmpty() && w[0].code > 0x2E80) return x.contains(w)
            var from = 0
            while (true) {
                val i = x.indexOf(w, from)
                if (i < 0) return false
                val l = i == 0 || !Character.isLetterOrDigit(x[i - 1])
                val e = i + w.length
                val r = e >= x.length || !Character.isLetterOrDigit(x[e])
                if (l && r) return true
                from = i + 1
            }
        }
    }

    private var lastBlock = 0L
    private var lastGuard = 0L
    private var lastTickEl = 0L
    private var instUninstall = false
    private var label = "muslim lifestyle"
    private var fb: FloatBtn? = null
    private var selfFg = false
    private var lastMenuScan = 0L
    private var menuHot = 0L
    private val dtViews = ArrayList<View>()
    private var dtScanAt = 0L
    private var dtPending = false
    private var homeP = ""
    private var homeAt = 0L
    @Volatile private var scanPending = false
    private var lastWordHit = 0L
    private var lastScanAt = 0L
    private var wth: HandlerThread? = null
    private var wh: Handler? = null
    private var rcPkg: String? = null
    private var rcLabel = ""
    private var rcAt = 0L
    private var rcBusy = false
    private var rcLastRect: Rect? = null
    private var rcWait = 0
    private var rcTry = 0
    private var rcCount0 = 0
    private var rcScr = 0
    private var rcUnl = 0

    private val hd = Handler(Looper.getMainLooper())
    private var curPkg: String? = null
    private var lastAsk = 0L
    private var lastShort = 0L
    private var lastSite = 0L
    private var remindedFor = 0L
    private var ticking = false
    private var launch: Set<String> = HashSet()
    private var launchAt = 0L
    private var wm: WindowManager? = null
    private var bar: Bar? = null

    private class RcPick {
        var node: AccessibilityNodeInfo? = null
        var card: AccessibilityNodeInfo? = null
        var rect = Rect()
        var count = 0
        var vis = 0f
    }

    private class Bar(c: Context) : View(c) {
        private val pt = Paint()
        private var frac = 1f
        fun set(f: Float) {
            frac = f.coerceIn(0f, 1f)
            invalidate()
        }

        override fun onDraw(c: Canvas) {
            pt.color = if (frac > 0.3f) 0xFFD9915A.toInt() else if (frac > 0.1f) 0xFFF2A93B.toInt() else 0xFFE5484D.toInt()
            c.drawRect(0f, 0f, width * frac, height.toFloat(), pt)
        }
    }

    override fun onConfigurationChanged(c: Configuration) {
        super.onConfigurationChanged(c)
        try { fb?.reclamp() } catch (_: Throwable) {}
    }

    override fun onUnbind(intent: Intent?): Boolean {
        if (INST === this) INST = null
        try { fb?.stop() } catch (_: Throwable) {}
        fb = null
        dtHide()
        hideBar()
        Sess.gray(this, false)
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        if (INST === this) INST = null
        try { fb?.stop() } catch (_: Throwable) {}
        fb = null
        dtHide()
        hideBar()
        Sess.gray(this, false)
        super.onDestroy()
    }

    override fun onServiceConnected() {
        INST = this
        try {
            fb?.stop()
            fb = FloatBtn(this).also { it.start() }
        } catch (_: Throwable) {
        }
        try {
            label = applicationInfo.loadLabel(packageManager).toString().lowercase(Locale.ROOT)
        } catch (_: Exception) {
        }
    }

    override fun onAccessibilityEvent(e: AccessibilityEvent?) {
        try {
            if (e == null) return
            if (fb != null && e.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
                fb?.windowChanged(e.packageName)
            }
            val pc = e.packageName ?: return
            val pkg = pc.toString()
            val t = e.eventType
            if (pkg == packageName) {
                selfFg = true
            } else if (isImeWindow(e)) {
                if (selfFg) return
            } else {
                selfFg = false
            }
            if (rcPkg != null && pkg != packageName &&
                (t == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED || t == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) &&
                rcEvent()
            ) return
            if (pkg != packageName && (Filtr.on(this) || Blk.on(this)) && (menuLong(e, pkg) || iconMenuGuard(e, pkg))) return
            if (pkg != packageName && dtGuard(e, pkg)) return
            if (pkg == packageName) {
                if (t == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
                    val cn = e.className
                    if (cn != null && cn.toString().contains("MainActivity")) sxLeave()
                }
                return
            }
            val blk = Blk.on(this)
            val sx = Sess.relevant(this)
            val al = Filtr.on(this)
            if (!blk && !sx && !al) return
            if (al && t == AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED) {
                alErase(e)
                return
            }
            if (al && (t == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED || t == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED || t == AccessibilityEvent.TYPE_VIEW_SCROLLED)) {
                if (!quickWords(e, pkg)) alScreenSoon()
            }
            if (t != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED && t != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) return
            val now = System.currentTimeMillis()
            if (sx && sessGuard(pkg, t, e, now)) return
            if (!blk && !al) return
            if (blk && Blk.pkgs(this).contains(pkg)) {
                if (now - lastBlock < 900) return
                lastBlock = now
                startActivity(
                    Intent(this, BlockActivity::class.java)
                        .putExtra("pkg", pkg)
                        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
                )
                return
            }
            if (isInstaller(pkg)) {
                if (t == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
                    val cn = e.className
                    instUninstall = cn != null && cn.toString().lowercase(Locale.ROOT).contains("uninstall")
                }
                if (!instUninstall && !looksUninstall(root(e))) return
                if (now - lastGuard < 250) return
                lastGuard = now
                guard(e)
                return
            }
            if (isSys(pkg)) {
                if (now - lastGuard < 250) return
                lastGuard = now
                if (PermGate.active(this)) return
                guard(e)
            }
        } catch (_: Throwable) {
        }
    }

    @Suppress("DEPRECATION")
    private fun isImeWindow(e: AccessibilityEvent): Boolean {
        return try {
            val wid = e.windowId
            if (wid < 0) return false
            val ws = windows ?: return false
            var r = false
            for (w in ws) {
                if (w == null) continue
                if (!r && w.id == wid && w.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD) r = true
                try { w.recycle() } catch (_: Throwable) {}
            }
            r
        } catch (_: Throwable) {
            false
        }
    }

    private fun isHome(p: String): Boolean {
        if (p.contains("launcher") || p.contains("recents") || p.contains("home")) return true
        return try {
            val r = packageManager.resolveActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)
            r?.activityInfo != null && p == r.activityInfo.packageName
        } catch (_: Exception) {
            false
        }
    }

    private fun isInstaller(p: String): Boolean = p.contains("packageinstaller")

    private fun looksUninstall(n: AccessibilityNodeInfo?): Boolean = scanUn(n, 0, intArrayOf(0))

    private fun scanUn(n: AccessibilityNodeInfo?, d: Int, cnt: IntArray): Boolean {
        if (n == null || d > 40 || cnt[0] > 600) return false
        cnt[0]++
        val a = n.text
        if (a != null) {
            val x = a.toString().lowercase(Locale.ROOT)
            if (x.contains("uninstall") || x.contains("удалить") || x.contains("удаление") ||
                x.contains("o'chir") || x.contains("o’chir") || x.contains("o‘chir") || x.contains("kaldır")
            ) return true
        }
        for (i in 0 until n.childCount) {
            if (scanUn(n.getChild(i), d + 1, cnt)) return true
        }
        return false
    }

    private fun menuCollect(
        n: AccessibilityNodeInfo?,
        d: Int,
        cnt: IntArray,
        un: MutableList<AccessibilityNodeInfo>,
        ic: MutableList<AccessibilityNodeInfo>
    ) {
        if (n == null || d > 40 || cnt[0] > 900) return
        cnt[0]++
        val a = n.text
        val b = n.contentDescription
        if (menuUninstallText(a) || menuUninstallText(b)) {
            un.add(n)
        } else {
            val x = a?.toString()?.lowercase(Locale.ROOT) ?: ""
            val y = b?.toString()?.lowercase(Locale.ROOT) ?: ""
            if (label.isNotEmpty() && (x.contains(label) || y.contains(label))) ic.add(n)
        }
        for (i in 0 until n.childCount) menuCollect(n.getChild(i), d + 1, cnt, un, ic)
    }

    private fun menuLong(e: AccessibilityEvent, pkg: String): Boolean {
        try {
            if (e.eventType != AccessibilityEvent.TYPE_VIEW_LONG_CLICKED || !homeApp(pkg)) return false
            var mine = false
            val lb = if (label.length > 2) label else "muslim lifestyle"
            val d = e.contentDescription
            if (d != null && d.toString().lowercase(Locale.ROOT).contains(lb)) mine = true
            val tl = e.text
            if (!mine && tl != null) {
                for (c in tl) if (c != null && c.toString().lowercase(Locale.ROOT).contains(lb)) mine = true
            }
            if (!mine) {
                val s = e.source
                if (s != null) {
                    val a = s.text
                    val b = s.contentDescription
                    if ((a != null && a.toString().lowercase(Locale.ROOT).contains(lb)) ||
                        (b != null && b.toString().lowercase(Locale.ROOT).contains(lb))
                    ) mine = true
                }
            }
            if (!mine) return false
            menuHot = System.currentTimeMillis()
            performGlobalAction(GLOBAL_ACTION_BACK)
            val mh = Handler(Looper.getMainLooper())
            val back = Runnable { try { performGlobalAction(GLOBAL_ACTION_BACK) } catch (_: Throwable) {} }
            mh.postDelayed(back, 100)
            mh.postDelayed(back, 300)
            return true
        } catch (_: Throwable) {
        }
        return false
    }

    private fun iconMenuGuard(e: AccessibilityEvent, pkg: String): Boolean {
        try {
            val t = e.eventType
            if (t != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED && t != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED) return false
            if (!homeApp(pkg)) return false
            val now = System.currentTimeMillis()
            if (now - lastMenuScan < 120) return false
            lastMenuScan = now
            val r = root(e) ?: return false
            val un = ArrayList<AccessibilityNodeInfo>()
            val ic = ArrayList<AccessibilityNodeInfo>()
            menuCollect(r, 0, intArrayOf(0), un, ic)
            if (un.isEmpty()) return false
            if (ic.isEmpty()) {
                try {
                    windows?.forEach { w ->
                        w.root?.let { wr -> menuCollect(wr, 0, intArrayOf(0), ArrayList(), ic) }
                    }
                } catch (_: Throwable) {
                }
            }
            if (now - menuHot < 3000) {
                lastMenuScan = now - 60
                performGlobalAction(GLOBAL_ACTION_BACK)
                return true
            }
            if (ic.isEmpty()) return false
            val gap = (32 * resources.displayMetrics.density).toInt()
            for (u in un) {
                val ub = Rect()
                u.getBoundsInScreen(ub)
                if (ub.isEmpty) continue
                for (i in ic) {
                    val ib = Rect()
                    i.getBoundsInScreen(ib)
                    if (ib.isEmpty) continue
                    val vg = if (ib.top >= ub.bottom) ib.top - ub.bottom else if (ub.top >= ib.bottom) ub.top - ib.bottom else 0
                    val hx = ib.right > ub.left - gap && ib.left < ub.right + gap
                    if (vg <= gap && hx) {
                        lastMenuScan = now - 60
                        performGlobalAction(GLOBAL_ACTION_BACK)
                        return true
                    }
                }
            }
        } catch (_: Throwable) {
        }
        return false
    }

    private fun scanTitleSvc(n: AccessibilityNodeInfo?, d: Int, cnt: IntArray): Boolean {
        if (n == null || d > 40 || cnt[0] > 600) return false
        cnt[0]++
        val id = n.viewIdResourceName
        val tx = n.text
        if (id != null && tx != null) {
            val i = id.lowercase(Locale.ROOT)
            if ((i.contains("toolbar") || i.contains("action_bar") || i.contains("app_bar")) &&
                tx.toString().lowercase(Locale.ROOT).contains("muslim lifestyle bloklash")
            ) return true
        }
        for (i in 0 until n.childCount) {
            if (scanTitleSvc(n.getChild(i), d + 1, cnt)) return true
        }
        return false
    }

    private fun dtCollect(
        n: AccessibilityNodeInfo?,
        d: Int,
        cnt: IntArray,
        out: MutableList<Rect>,
        W: Int,
        H: Int
    ) {
        if (n == null || d > 40 || cnt[0] > 900 || out.size >= 6) return
        cnt[0]++
        val tx = n.text
        if (tx != null && tx.length <= 30 && dtTitle(tx.toString().trim().lowercase(Locale.ROOT))) {
            val i = n.viewIdResourceName?.lowercase(Locale.ROOT) ?: ""
            if (!(i.contains("toolbar") || i.contains("action_bar") || i.contains("app_bar") || i.contains("collapsing"))) {
                var p: AccessibilityNodeInfo? = n
                var row: AccessibilityNodeInfo? = null
                var g = 0
                while (p != null && g < 5) {
                    if (p.isClickable) { row = p; break }
                    p = p.parent
                    g++
                }
                val b = Rect()
                row?.getBoundsInScreen(b)
                if (row == null || b.isEmpty || b.height() > H * 0.2) {
                    n.getBoundsInScreen(b)
                    val pad = (16 * resources.displayMetrics.density).toInt()
                    b.left = 0
                    b.right = W
                    b.top -= pad
                    b.bottom += pad
                }
                if (!b.isEmpty) out.add(b)
            }
        }
        for (i in 0 until n.childCount) dtCollect(n.getChild(i), d + 1, cnt, out, W, H)
    }

    private fun dtHide() {
        try {
            for (v in dtViews) {
                try { wm?.removeView(v) } catch (_: Throwable) {}
            }
        } catch (_: Throwable) {
        }
        dtViews.clear()
    }

    @Suppress("DEPRECATION")
    private fun dtApply(rs: List<Rect>) {
        try {
            if (wm == null) wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
            while (dtViews.size > rs.size) {
                val v = dtViews.removeAt(dtViews.size - 1)
                try { wm?.removeView(v) } catch (_: Throwable) {}
            }
            for (i in rs.indices) {
                val b = rs[i]
                if (i < dtViews.size) {
                    val v = dtViews[i]
                    val lp = v.layoutParams as WindowManager.LayoutParams
                    if (lp.x != b.left || lp.y != b.top || lp.width != b.width() || lp.height != b.height()) {
                        lp.x = b.left; lp.y = b.top; lp.width = b.width(); lp.height = b.height()
                        wm?.updateViewLayout(v, lp)
                    }
                } else {
                    val v = View(this).apply {
                        isClickable = true
                        setOnTouchListener { _, _ -> true }
                        importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO
                    }
                    val lp = WindowManager.LayoutParams(
                        b.width(), b.height(),
                        WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                        WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
                            or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                        PixelFormat.TRANSLUCENT
                    ).apply {
                        gravity = Gravity.TOP or Gravity.LEFT
                        x = b.left
                        y = b.top
                    }
                    wm?.addView(v, lp)
                    dtViews.add(v)
                }
            }
        } catch (_: Throwable) {
        }
    }

    private fun dtScan() {
        dtPending = false
        dtScanAt = System.currentTimeMillis()
        try {
            if (!(Filtr.on(this) || Blk.on(this))) {
                dtHide()
                return
            }
            val r = rootInActiveWindow
            val pc = r?.packageName
            if (r == null || pc == null || !pc.toString().contains("settings")) return
            val dm = resources.displayMetrics
            val rs = ArrayList<Rect>()
            dtCollect(r, 0, intArrayOf(0), rs, dm.widthPixels, dm.heightPixels)
            if (rs.isEmpty()) dtHide() else dtApply(rs)
        } catch (_: Throwable) {
        }
    }

    private fun dtGuard(e: AccessibilityEvent, pkg: String): Boolean {
        try {
            if (!(Filtr.on(this) || Blk.on(this))) {
                if (dtViews.isNotEmpty()) dtHide()
                return false
            }
            val t = e.eventType
            if (!pkg.contains("settings")) {
                if (t == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED && dtViews.isNotEmpty() &&
                    !pkg.startsWith("com.android.systemui") && !pkg.contains("inputmethod") &&
                    !pkg.contains("keyboard") && !pkg.contains("latin")
                ) dtHide()
                return false
            }
            if (t != AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED &&
                t != AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED &&
                t != AccessibilityEvent.TYPE_VIEW_SCROLLED
            ) return false
            val cn = e.className
            var opened = cn != null && (cn.toString().lowercase(Locale.ROOT).contains("datetime") ||
                cn.toString().lowercase(Locale.ROOT).contains("privatedns") ||
                cn.toString().lowercase(Locale.ROOT).contains("vpnsettings"))
            if (!opened && t == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
                val rr = root(e)
                opened = scanTitle(rr, 0, intArrayOf(0)) || scanTitleSvc(rr, 0, intArrayOf(0))
            }
            if (opened) {
                dtHide()
                performGlobalAction(GLOBAL_ACTION_HOME)
                return true
            }
            val now = System.currentTimeMillis()
            if (now - dtScanAt >= 100) {
                dtScan()
            } else if (!dtPending) {
                dtPending = true
                hd.postDelayed({ dtScan() }, 120)
            }
        } catch (_: Throwable) {
        }
        return false
    }

    private fun isSys(p: String): Boolean =
        p.contains("settings") || p.contains("permissioncontroller") ||
            p.contains("securitycenter") || p.contains("lbe.security") || p.contains("deviceadmin")

    private fun guard(e: AccessibilityEvent) {
        val cn = e.className
        if (cn != null) {
            val c = cn.toString().lowercase(Locale.ROOT)
            if ((c.contains("deviceadmin") || c.contains("uninstall")) && hasLabel(root(e))) {
                performGlobalAction(GLOBAL_ACTION_HOME)
                return
            }
        }
        if (hasLabel(root(e))) performGlobalAction(GLOBAL_ACTION_HOME)
    }

    private fun root(e: AccessibilityEvent): AccessibilityNodeInfo? = rootInActiveWindow ?: e.source

    private fun hasLabel(n: AccessibilityNodeInfo?): Boolean = scan(n, 0, intArrayOf(0))

    private fun scan(n: AccessibilityNodeInfo?, d: Int, cnt: IntArray): Boolean {
        if (n == null || d > 40 || cnt[0] > 600) return false
        cnt[0]++
        val a = n.text
        val b = n.contentDescription
        if (a != null && a.toString().lowercase(Locale.ROOT).contains(label)) return true
        if (b != null && b.toString().lowercase(Locale.ROOT).contains(label)) return true
        for (i in 0 until n.childCount) {
            if (scan(n.getChild(i), d + 1, cnt)) return true
        }
        return false
    }

    private fun alErase(e: AccessibilityEvent) {
        try { eraseNode(e.source) } catch (_: Throwable) {}
    }

    private fun eraseNode(n: AccessibilityNodeInfo?) {
        try {
            if (n == null || !n.isEditable || n.isPassword) return
            if (Build.VERSION.SDK_INT >= 26 && n.isShowingHintText) return
            val tx = n.text
            if (tx == null || tx.isEmpty() || tx.length > 5000) return
            val r = Filtr.erase(this, tx.toString()) ?: return
            val b = Bundle().apply { putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, r.text) }
            n.performAction(AccessibilityNodeInfo.ACTION_SET_TEXT, b)
            val s = Bundle().apply {
                putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_START_INT, r.pos)
                putInt(AccessibilityNodeInfo.ACTION_ARGUMENT_SELECTION_END_INT, r.pos)
            }
            n.performAction(AccessibilityNodeInfo.ACTION_SET_SELECTION, s)
            Filtr.hit(this)
        } catch (_: Throwable) {
        }
    }

    private fun homeApp(p: String): Boolean {
        val now = System.currentTimeMillis()
        if (now - homeAt > 30000) {
            homeAt = now
            homeP = try {
                val r = packageManager.resolveActivity(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_HOME), 0)
                r?.activityInfo?.packageName ?: ""
            } catch (_: Exception) {
                ""
            }
        }
        return p == homeP || p.contains("launcher")
    }

    private fun nsIgnore(p: String): Boolean =
        p == "android" || p.startsWith("com.android.systemui") || p.contains("inputmethod") ||
            p.contains("keyboard") || p.contains("latin") || p.contains("settings") ||
            p.contains("packageinstaller") || p.contains("permissioncontroller") || p.contains("incallui") ||
            p.contains("dialer") || p.contains("telecom") || p.contains("emergency") || homeApp(p)

    @Synchronized
    private fun wHandler(): Handler {
        if (wh == null) {
            wth = HandlerThread("al-words", Process.THREAD_PRIORITY_URGENT_DISPLAY).also { it.start() }
            wh = Handler(wth!!.looper)
        }
        return wh!!
    }

    private fun ownFront(): Boolean {
        return try {
            val r = rootInActiveWindow ?: return false
            r.packageName?.toString() == packageName
        } catch (_: Throwable) {
            false
        }
    }

    private fun wordHit(pkg: String) {
        if (ownFront()) return
        val now = System.currentTimeMillis()
        if (now - lastWordHit < 2000) return
        lastWordHit = now
        Filtr.hit(this)
        performGlobalAction(GLOBAL_ACTION_HOME)
        startActivity(
            Intent(this, BlockActivity::class.java)
                .putExtra("nsfw", true)
                .putExtra("why", "word")
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        )
        exitApp(pkg)
    }

    @Suppress("DEPRECATION")
    private fun exitApp(pkg: String?) {
        try {
            if (pkg.isNullOrEmpty() || pkg == packageName || nsIgnore(pkg)) return
            if (packageManager.getLaunchIntentForPackage(pkg) == null) return
            val lb = try {
                packageManager.getApplicationLabel(packageManager.getApplicationInfo(pkg, 0)).toString()
            } catch (_: Throwable) {
                ""
            }
            if (lb.trim().isEmpty()) return
            try {
                (getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager)?.killBackgroundProcesses(pkg)
            } catch (_: Throwable) {
            }
            rcPkg = pkg
            rcLabel = lb.trim().lowercase(Locale.ROOT)
            rcBusy = false
            rcLastRect = null
            rcWait = 0; rcTry = 0; rcScr = 0; rcUnl = 0; rcCount0 = 0
            rcAt = System.currentTimeMillis()
            val mark = rcAt
            hd.postDelayed({
                if (rcPkg != null && rcAt == mark) {
                    rcPkg = null; rcBusy = false
                    performGlobalAction(GLOBAL_ACTION_HOME)
                }
            }, 12000)
            hd.postDelayed({
                try {
                    if (rcPkg != null && rcAt == mark) performGlobalAction(GLOBAL_ACTION_RECENTS)
                } catch (_: Throwable) {
                    rcPkg = null
                }
            }, 250)
        } catch (_: Throwable) {
        }
    }

    private fun isRecentsPkg(p: String?): Boolean =
        p != null && (homeApp(p) || p.startsWith("com.android.systemui") || p.contains("launcher") || p.contains("quickstep"))

    private fun rcMatch(s: CharSequence?): Boolean {
        if (s == null || rcLabel.isEmpty()) return false
        val x = s.toString().trim().lowercase(Locale.ROOT)
        return x == rcLabel || x.startsWith("$rcLabel,") || x.startsWith("$rcLabel\n")
    }

    private fun rcCollect(n: AccessibilityNodeInfo?, d: Int, cnt: IntArray, out: MutableList<AccessibilityNodeInfo>) {
        if (n == null || d > 40 || cnt[0] > 1200) return
        cnt[0]++
        if (rcMatch(n.text) || rcMatch(n.contentDescription)) out.add(n)
        for (i in 0 until n.childCount) rcCollect(n.getChild(i), d + 1, cnt, out)
    }

    private fun rcCardOf(n: AccessibilityNodeInfo, W: Int, H: Int): AccessibilityNodeInfo? {
        var p: AccessibilityNodeInfo? = n
        var g = 0
        while (p != null && g < 8) {
            val b = Rect()
            p.getBoundsInScreen(b)
            if (b.height() >= H / 4 && b.width() >= W / 4 && b.width() < W * 0.95) return p
            p = p.parent
            g++
        }
        return null
    }

    private fun rcPick(root: AccessibilityNodeInfo): RcPick? {
        val dm = resources.displayMetrics
        val W = dm.widthPixels
        val H = dm.heightPixels
        val hits = ArrayList<AccessibilityNodeInfo>()
        rcCollect(root, 0, intArrayOf(0), hits)
        val seen = ArrayList<Rect>()
        var best: RcPick? = null
        var bestScore = Double.MAX_VALUE
        for (n in hits) {
            val card = rcCardOf(n, W, H)
            val rc = Rect()
            (card ?: n).getBoundsInScreen(rc)
            if (seen.any { it == rc }) continue
            seen.add(rc)
            val area = maxOf(1, rc.width()).toLong() * maxOf(1, rc.height())
            val vr = Rect(rc)
            val v = if (vr.intersect(0, 0, W, H)) (vr.width().toLong() * vr.height()).toFloat() / area else 0f
            val score = abs(rc.centerX() - W / 2.0) + if (v < 0.3f) 2.0 * W else 0.0
            if (score < bestScore) {
                bestScore = score
                best = RcPick().apply {
                    this.node = n; this.card = card; this.rect = rc; this.vis = v
                }
            }
        }
        best?.count = seen.size
        return best
    }

    private fun rcEvent(): Boolean {
        try {
            if (rcPkg == null) return false
            if (System.currentTimeMillis() - rcAt > 12000) {
                rcPkg = null; rcBusy = false
                performGlobalAction(GLOBAL_ACTION_HOME)
                return false
            }
            if (rcBusy) return true
            val r = rootInActiveWindow ?: return false
            val rp = r.packageName?.toString() ?: ""
            if (!isRecentsPkg(rp)) return false
            if (rcPick(r) == null) return true
            rcBusy = true
            rcLastRect = null
            rcWait = 0; rcTry = 0; rcScr = 0; rcUnl = 0; rcCount0 = 0
            hd.postDelayed({ rcAct() }, 300)
            return true
        } catch (_: Throwable) {
        }
        return false
    }

    private fun rcLater(ms: Long) {
        hd.postDelayed({ rcAct() }, ms)
    }

    private fun rcGesture(x1: Int, y1: Int, x2: Int, y2: Int, dur: Long, after: Runnable) {
        try {
            if (Build.VERSION.SDK_INT < 24) { after.run(); return }
            val path = Path().apply { moveTo(x1.toFloat(), y1.toFloat()); lineTo(x2.toFloat(), y2.toFloat()) }
            val gb = GestureDescription.Builder().addStroke(GestureDescription.StrokeDescription(path, 0, dur))
            val ok = dispatchGesture(gb.build(), object : GestureResultCallback() {
                override fun onCompleted(g: GestureDescription?) { after.run() }
                override fun onCancelled(g: GestureDescription?) { after.run() }
            }, null)
            if (!ok) after.run()
        } catch (_: Throwable) {
            after.run()
        }
    }

    private fun rcFindWords(n: AccessibilityNodeInfo?, ws: Array<String>, d: Int, cnt: IntArray): AccessibilityNodeInfo? {
        if (n == null || d > 40 || cnt[0] > 1200) return null
        cnt[0]++
        val candidates = arrayOf(n.text, n.contentDescription)
        for (s in candidates) {
            if (s == null) continue
            val x = s.toString().lowercase(Locale.ROOT)
            if (x.length > 60) continue
            if (rcLabel.isNotEmpty() && x.contains(rcLabel)) continue
            for (w in ws) if (rcHasWord(x, w)) return n
        }
        for (i in 0 until n.childCount) {
            rcFindWords(n.getChild(i), ws, d + 1, cnt)?.let { return it }
        }
        return null
    }

    private fun rcClickSmall(n: AccessibilityNodeInfo): Boolean {
        return try {
            val dm = resources.displayMetrics
            val b = Rect()
            n.getBoundsInScreen(b)
            if (b.isEmpty || b.width() > dm.widthPixels / 3 || b.height() > dm.heightPixels / 6) return false
            if (n.isClickable && n.performAction(AccessibilityNodeInfo.ACTION_CLICK)) return true
            val p = n.parent
            if (p != null && p.isClickable) {
                val pb = Rect()
                p.getBoundsInScreen(pb)
                if (pb.width() <= dm.widthPixels / 3 && pb.height() <= dm.heightPixels / 6 &&
                    p.performAction(AccessibilityNodeInfo.ACTION_CLICK)
                ) return true
            }
            if (Build.VERSION.SDK_INT < 24) return false
            rcGesture(b.centerX(), b.centerY(), b.centerX(), b.centerY(), 60, Runnable {})
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun rcUnlock(root: AccessibilityNodeInfo, pk: RcPick): Boolean {
        try {
            val it = rcFindWords(root, RC_UNLOCK, 0, intArrayOf(0))
            if (it != null && rcClickSmall(it)) return true
            val lk = rcFindWords(pk.card ?: pk.node, RC_LOCKED, 0, intArrayOf(0))
            if (lk != null && rcClickSmall(lk)) return true
        } catch (_: Throwable) {
        }
        return false
    }

    private fun rcAct() {
        try {
            if (rcPkg == null) return
            val r = rootInActiveWindow
            val rp = r?.packageName?.toString() ?: ""
            if (r == null || !isRecentsPkg(rp)) {
                rcBusy = false
                return
            }
            val pk = rcPick(r)
            if (pk == null) {
                if (rcTry > 0) rcDone() else rcBusy = false
                return
            }
            if (rcTry == 0 && rcCount0 == 0) rcCount0 = pk.count
            if (rcTry > 0 && pk.count < rcCount0) {
                rcDone()
                return
            }
            if (rcLastRect == null || rcLastRect != pk.rect) {
                rcLastRect = Rect(pk.rect)
                if (++rcWait <= 10) {
                    rcLater(150)
                    return
                }
            }
            val dm = resources.displayMetrics
            val W = dm.widthPixels
            val H = dm.heightPixels
            if (pk.vis < 0.5f && rcScr < 2) {
                rcScr++
                val dir = if (pk.rect.centerX() < W / 2) 1 else -1
                rcGesture(
                    (W * if (dir > 0) 0.25 else 0.75).toInt(), H / 2,
                    (W * if (dir > 0) 0.75 else 0.25).toInt(), H / 2, 250
                ) {
                    rcLastRect = null; rcWait = 0; rcLater(450)
                }
                return
            }
            if (rcTry >= 1 && rcUnl < 2) {
                if (rcUnlock(r, pk)) {
                    rcUnl++; rcLastRect = null; rcWait = 0; rcLater(650)
                    return
                }
                rcUnl = 2
            }
            if (rcTry >= 4) { rcDone(); return }
            rcTry++
            val t = pk.card ?: pk.node
            if (t != null && t.actionList.contains(AccessibilityNodeInfo.AccessibilityAction.ACTION_DISMISS) &&
                t.performAction(AccessibilityNodeInfo.ACTION_DISMISS)
            ) {
                rcLater(550)
                return
            }
            val vr = Rect(pk.rect)
            if (!vr.intersect(0, 0, W, H)) {
                rcLater(300)
                return
            }
            val x = vr.centerX()
            val y = vr.centerY()
            rcGesture(x, y, x, maxOf(10, y - (H * 0.55).toInt()), 180) { rcLater(550) }
        } catch (_: Throwable) {
            rcDone()
        }
    }

    private fun rcDone() {
        rcPkg = null
        rcBusy = false
        rcLastRect = null
        hd.postDelayed({ performGlobalAction(GLOBAL_ACTION_HOME) }, 400)
    }

    private fun quickWords(e: AccessibilityEvent, pkg: String): Boolean {
        try {
            if (e.isPassword || nsIgnore(pkg)) return false
            val src = e.source
            if (src != null && src.isEditable) {
                eraseNode(src)
                return false
            }
            e.text?.forEach { a ->
                if (a != null && a.length in 2..20000 && Filtr.find(this, a.toString()) != null) {
                    wordHit(pkg)
                    return true
                }
            }
            val b = e.contentDescription
            if (b != null && b.length in 2..20000 && Filtr.find(this, b.toString()) != null) {
                wordHit(pkg)
                return true
            }
        } catch (_: Throwable) {
        }
        return false
    }

    private val scanRun = Runnable {
        scanPending = false
        lastScanAt = System.currentTimeMillis()
        try {
            if (!Filtr.on(this)) return@Runnable
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            if (pm != null && !pm.isInteractive) return@Runnable
            val r = rootInActiveWindow ?: return@Runnable
            val p = r.packageName?.toString() ?: return@Runnable
            if (p == packageName || nsIgnore(p)) return@Runnable
            val w = scanWords(r, 0, intArrayOf(0)) ?: return@Runnable
            wordHit(p)
        } catch (_: Throwable) {
        }
    }

    private fun alScreenSoon() {
        if (scanPending) return
        scanPending = true
        val d = 60 - (System.currentTimeMillis() - lastScanAt)
        wHandler().postDelayed(scanRun, if (d > 0) d else 0)
    }

    private fun scanWords(n: AccessibilityNodeInfo?, d: Int, cnt: IntArray): String? {
        if (n == null || d > 60 || cnt[0] > 2500) return null
        cnt[0]++
        try {
            if (n.isEditable) {
                eraseNode(n)
            } else if (!n.isPassword) {
                val hint = Build.VERSION.SDK_INT >= 26 && n.isShowingHintText
                val a = if (hint) null else n.text
                val b = n.contentDescription
                if (a != null && a.length in 2..20000) Filtr.find(this, a.toString())?.let { return it }
                if (b != null && b.length in 2..20000) Filtr.find(this, b.toString())?.let { return it }
            }
        } catch (_: Throwable) {
        }
        for (i in 0 until n.childCount) {
            val c = n.getChild(i) ?: continue
            if (!c.isVisibleToUser) continue
            scanWords(c, d + 1, cnt)?.let { return it }
        }
        return null
    }

    private fun launchable(pkg: String): Boolean {
        val now = System.currentTimeMillis()
        if (now - launchAt > 60000 || launch.isEmpty()) {
            try {
                val n = HashSet<String>()
                val l = packageManager.queryIntentActivities(Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER), 0)
                for (r in l) n.add(r.activityInfo.packageName)
                launch = n
                launchAt = now
            } catch (_: Exception) {
            }
        }
        if (!launch.contains(pkg)) return false
        val lp = pkg.lowercase(Locale.ROOT)
        return !(lp.contains("settings") || lp.contains("packageinstaller") || lp.contains("permissioncontroller") ||
            lp.contains("dialer") || lp.contains("incallui") || lp.contains("telecom") ||
            lp.contains("emergency") || lp.contains("inputmethod") || lp.contains("keyboard"))
    }

    private fun owned(pkg: String): Boolean = Blk.on(this) && Blk.pkgs(this).contains(pkg)

    private fun sessGuard(pkg: String, t: Int, e: AccessibilityEvent, now: Long): Boolean {
        val state = t == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
        if (isHome(pkg)) {
            if (state) sxLeave()
            return false
        }
        if (!launchable(pkg)) return false
        if (state && pkg != curPkg) {
            if (curPkg != null) sxLeave()
            curPkg = pkg
            return enter(pkg, now)
        }
        if (pkg != curPkg) return false
        detect(pkg, e, now)
        return false
    }

    private fun enter(pkg: String, now: Long): Boolean {
        hideBar()
        if (owned(pkg)) return false
        val bu = Sess.blockedUntil(this, pkg, now)
        if (bu > now) return showBlocked(pkg, bu, now)
        Sess.gray(this, Sess.flag(this, "mono", false) && Sess.set(this, "monoPk").contains(pkg))
        if (!Sess.askOn(this) || !Sess.set(this, "askPk").contains(pkg)) {
            startTicker()
            return false
        }
        if (Sess.valid(this, pkg, now)) {
            Sess.clearLeft(this)
            startTicker()
            return false
        }
        startTicker()
        return ask(pkg, "ask", now)
    }

    private fun ask(pkg: String, mode: String, now: Long): Boolean {
        if (now - lastAsk < 1500) return true
        lastAsk = now
        startActivity(
            Intent(this, AskActivity::class.java)
                .putExtra("pkg", pkg)
                .putExtra("mode", mode)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        )
        return true
    }

    private fun showBlocked(pkg: String, until: Long, now: Long): Boolean {
        if (now - lastBlock < 900) return true
        lastBlock = now
        startActivity(
            Intent(this, BlockActivity::class.java)
                .putExtra("pkg", pkg)
                .putExtra("until", until)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
        )
        return true
    }

    private fun sxLeave() {
        lastTickEl = 0
        if (curPkg != null && curPkg == Sess.sPkg(this)) Sess.markLeft(this)
        curPkg = null
        hideBar()
        Sess.gray(this, false)
    }

    private val tick = Runnable {
        ticking = false
        try {
            val cp = curPkg
            if (cp == null) {
                lastTickEl = 0
                return@Runnable
            }
            startTicker()
            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
            if (pm != null && !pm.isInteractive) {
                lastTickEl = 0
                return@Runnable
            }
            val now = System.currentTimeMillis()
            if (owned(cp)) { hideBar(); return@Runnable }
            val bu = Sess.blockedUntil(this, cp, now)
            if (bu > now) {
                hideBar()
                if (!Sess.askUp && !BlockActivity.UP) showBlocked(cp, bu, now)
                return@Runnable
            }
            if (!Sess.askOn(this) || !Sess.set(this, "askPk").contains(cp)) {
                hideBar()
                return@Runnable
            }
            if (Sess.askUp) { hideBar(); return@Runnable }
            val sp = Sess.sPkg(this)
            val until = Sess.sUntil(this)
            val total = Sess.sTotal(this)
            if (sp == cp && until > now) {
                val rem = until - now
                showBar(rem, total)
                if (Sess.flag(this, "remind", true) && rem <= 60000 && total >= 180000 && remindedFor != until) {
                    remindedFor = until
                    Toast.makeText(this, "1 daqiqa qoldi", Toast.LENGTH_LONG).show()
                }
            } else {
                hideBar()
                ask(cp, if (sp == cp && until > 0) "expired" else "ask", now)
            }
        } catch (_: Throwable) {
        }
    }

    private fun scanTitle(n: AccessibilityNodeInfo?, d: Int, cnt: IntArray): Boolean {
        if (n == null || d > 40 || cnt[0] > 600) return false
        cnt[0]++
        val id = n.viewIdResourceName
        val tx = n.text
        if (id != null && tx != null) {
            val i = id.lowercase(Locale.ROOT)
            if (i.contains("toolbar") || i.contains("action_bar") || i.contains("app_bar")) {
                val x = tx.toString().lowercase(Locale.ROOT)
                if (DT.any { x.contains(it) } || NB.any { x.contains(it) }) return true
            }
        }
        for (i in 0 until n.childCount) {
            if (scanTitle(n.getChild(i), d + 1, cnt)) return true
        }
        return false
    }

    private fun startTicker() {
        if (ticking) return
        ticking = true
        hd.postDelayed(tick, 1000)
    }

    @Suppress("DEPRECATION")
    private fun showBar(rem: Long, total: Long) {
        if (!Sess.flag(this, "bar", true) || total <= 0) {
            hideBar()
            return
        }
        try {
            if (wm == null) wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
            if (bar == null) {
                val b = Bar(this)
                val lp = WindowManager.LayoutParams(
                    WindowManager.LayoutParams.MATCH_PARENT,
                    (3 * resources.displayMetrics.density).toInt() + 1,
                    WindowManager.LayoutParams.TYPE_ACCESSIBILITY_OVERLAY,
                    WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
                        or WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                    PixelFormat.TRANSLUCENT
                ).apply { gravity = Gravity.TOP }
                wm?.addView(b, lp)
                bar = b
            }
            bar?.set(rem.toFloat() / total.toFloat())
        } catch (_: Throwable) {
            bar = null
        }
    }

    private fun hideBar() {
        try {
            bar?.let { wm?.removeView(it) }
        } catch (_: Throwable) {
        }
        bar = null
    }

    private fun detect(pkg: String, e: AccessibilityEvent, now: Long) {
        if (Sess.flag(this, "shorts", false) && now - lastShort > 700) {
            if ("com.zhiliaoapp.musically" == pkg || "com.ss.android.ugc.trill" == pkg) {
                lastShort = now
                performGlobalAction(GLOBAL_ACTION_HOME)
                Toast.makeText(this, "Qisqa videolar bloklangan", Toast.LENGTH_SHORT).show()
                return
            }
            for (r in SHORTS) {
                if (r[0] != pkg) continue
                lastShort = now
                if (hasId(root(e), r)) {
                    performGlobalAction(GLOBAL_ACTION_BACK)
                    Toast.makeText(this, "Qisqa videolar bloklangan", Toast.LENGTH_SHORT).show()
                    return
                }
            }
        }
        if (Sess.flag(this, "sites", false) && now - lastSite > 900) {
            if (BROWSERS.any { it == pkg }) {
                lastSite = now
                checkSite(pkg, root(e))
            }
        }
    }

    private fun hasId(n: AccessibilityNodeInfo?, tokens: Array<String>): Boolean = scanId(n, 0, intArrayOf(0), tokens)

    private fun scanId(n: AccessibilityNodeInfo?, d: Int, cnt: IntArray, tokens: Array<String>): Boolean {
        if (n == null || d > 40 || cnt[0] > 900) return false
        cnt[0]++
        val id = n.viewIdResourceName
        if (id != null) {
            val x = id.lowercase(Locale.ROOT)
            for (i in 1 until tokens.size) if (x.contains(tokens[i])) return true
        }
        for (i in 0 until n.childCount) {
            if (scanId(n.getChild(i), d + 1, cnt, tokens)) return true
        }
        return false
    }

    private fun blockedDomains(now: Long): Set<String> {
        val sites = Sess.flag(this, "sites", false)
        val out = HashSet<String>()
        if (sites) out.addAll(Sess.set(this, "domains"))
        val blk = Blk.on(this)
        val bp = if (blk) Blk.pkgs(this) else emptySet()
        for (r in SITES) {
            if (sites && (bp.contains(r[0]) || Sess.blockedUntil(this, r[0], now) > now)) {
                for (i in 1 until r.size) out.add(r[i])
            }
        }
        return out
    }

    private fun urlCollect(n: AccessibilityNodeInfo?, d: Int, cnt: IntArray, out: MutableList<AccessibilityNodeInfo>) {
        if (n == null || d > 30 || cnt[0] > 500 || out.size > 6) return
        cnt[0]++
        val id = n.viewIdResourceName
        if (id != null && n.text != null) {
            val x = id.lowercase(Locale.ROOT)
            if (x.contains("url") || x.contains("address") || x.contains("omnibox") || x.contains("location_bar")) out.add(n)
        }
        for (i in 0 until n.childCount) urlCollect(n.getChild(i), d + 1, cnt, out)
    }

    private fun checkSite(pkg: String, root: AccessibilityNodeInfo?) {
        if (root == null) return
        val dom = blockedDomains(System.currentTimeMillis())
        if (dom.isEmpty()) return
        var l: List<AccessibilityNodeInfo>? = root.findAccessibilityNodeInfosByViewId("$pkg:id/url_bar")
        if ((l == null || l.isEmpty()) && pkg == "com.sec.android.app.sbrowser") {
            l = root.findAccessibilityNodeInfosByViewId("$pkg:id/location_bar_edit_text")
        }
        if ((l == null || l.isEmpty()) && pkg.startsWith("org.mozilla")) {
            l = root.findAccessibilityNodeInfosByViewId("$pkg:id/mozac_browser_toolbar_url_view")
        }
        if ((l == null || l.isEmpty()) && pkg == "com.opera.browser") {
            l = root.findAccessibilityNodeInfosByViewId("$pkg:id/url_field")
        }
        if (l == null || l.isEmpty()) {
            val collected = ArrayList<AccessibilityNodeInfo>()
            urlCollect(root, 0, intArrayOf(0), collected)
            l = collected
        }
        for (n in l) {
            val tx = n.text ?: continue
            val u = tx.toString().lowercase(Locale.ROOT)
            for (dm in dom) {
                if (dm.length > 2 && u.contains(dm)) {
                    performGlobalAction(GLOBAL_ACTION_HOME)
                    startActivity(
                        Intent(this, BlockActivity::class.java)
                            .putExtra("site", dm)
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_NO_ANIMATION)
                    )
                    return
                }
            }
        }
    }

    override fun onInterrupt() {}
}
