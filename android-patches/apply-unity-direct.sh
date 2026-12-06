#!/bin/bash
# ============================================================
# apply-unity-direct.sh
# ------------------------------------------------------------
# مسار Unity Ads المباشر — لأجهزة بلا خدمات Google Play (HMS).
# ------------------------------------------------------------
# لماذا مسارٌ ثانٍ:
#   مزاد AdMob (الذي أضافه apply-unity-mediation.sh) يحتاج خدمات Google.
#   وأجهزة Huawei من Mate 30 وما بعدها بلا GMS — فلا يصلها إعلانٌ واحد
#   عبر المزاد. هذا المسار يُشغّل Unity مباشرةً عليها، بلا وسيط.
#
#   Game ID: 800486624
#   البانر:  BP_Banner_Android
#   البيني:  BP_Interstitial_Android
#
# ⚠️ موضع البانر — وهذا أدقّ ما في الملف:
#   التطبيق **حافة-إلى-حافة**: index.html فيه viewport-fit=cover،
#   وtargetSdk 36 يفرض ذلك أصلاً على أندرويد 15+. فعرضُ النشاط يمتدّ
#   خلف أشرطة النظام، وCSS هو من يحجز حشوات الأمان.
#
#   والدليل القاطع في FloatingAIChat.tsx:
#       bottom: calc(0.75rem + ${bannerH}px + env(safe-area-inset-bottom))
#   أي أن الشريط العائم يرتفع عن أسفل الشاشة بمقدار: شريط التنقّل، ثم
#   ارتفاع البانر، ثم فراغ. ومعناه أن البانر يشغل الشريط الذي يعلو
#   شريط التنقّل مباشرةً — لا الشريط الذي يغطّيه.
#
#   فالحشوة السفلية بمقدار إدراج أشرطة النظام **لازمة**. وبدونها يقع
#   البانر خلف شريط التنقّل فيُقتطع نصفه، ويحجز CSS مساحةً في المكان
#   الخطأ فيظهر فراغٌ وفوقه إعلانٌ مقطوع.
#
# ⚠️ عقد الارتفاع:
#   admob.ts يبثّ ارتفاع البانر في --banner-h، وكل تخطيط يحجز مساحته
#   عبر .pb-banner أو env(safe-area-inset-bottom). فبانر Unity يُبلّغ
#   ارتفاعه بالطريق نفسه (حدث unityBannerHeight)، فلا يتغيّر
#   AdBanner.tsx ولا أي تخطيط. إعادةُ استعمال منطقٍ مُجرَّب أسلمُ من
#   كتابة منطقٍ جديد لا يراه أحد قبل النشر.
#
# ⚠️ في مثال Unity الرسمي خطأ لم أنقله: يُمرّر
#   (Activity)getApplicationContext() وهو يرمي ClassCastException.
#   نُمرّر getActivity() الحقيقي.
#
# 🔌 مفتاح طوارئ: DISABLE_UNITY_DIRECT=1 يُلغي هذا السكربت وحده،
#    فيبقى مسار المزاد (apply-unity-mediation.sh) عاملاً.
#
# ⚠️ الترتيب: بعد apply-unity-mediation.sh (يحتاج مكتبة Unity في
#    build.gradle، وفحص GMS في البرنامج المساعد).
# ============================================================
set -u

if [ "${DISABLE_UNITY_DIRECT:-0}" = "1" ]; then
  echo "⏭️  DISABLE_UNITY_DIRECT=1 — تخطّي مسار Unity المباشر"
  exit 0
fi

PLUGIN=$(find android/app/src/main/java -name BubbleOverlayPlugin.java 2>/dev/null | head -1)
GRADLE="android/app/build.gradle"

[ -n "$PLUGIN" ] || { echo "❌ BubbleOverlayPlugin.java غير موجود"; exit 1; }
[ -f "$GRADLE" ]  || { echo "❌ $GRADLE غير موجود"; exit 1; }

grep -q "com.unity3d.ads:unity-ads" "$GRADLE" || {
  echo "❌ مكتبة Unity Ads غير موجودة في build.gradle."
  echo "   يجب تشغيل apply-unity-mediation.sh قبل هذا السكربت."
  exit 1
}
grep -q "checkGms" "$PLUGIN" || {
  echo "❌ فحص GMS غير موجود — شغّل apply-unity-mediation.sh أولاً."
  exit 1
}

python3 -I - "$PLUGIN" <<'PYEOF'
import re, sys
path = sys.argv[1]
with open(path, encoding='utf-8') as f:
    src = f.read()

if 'unityShowBanner' in src:
    print('ℹ️  مسار Unity المباشر موجود مسبقاً — لا تغيير')
    sys.exit(0)

imports = [
    'import android.app.Activity;',
    'import android.os.Build;',
    'import android.view.Gravity;',
    'import android.view.View;',
    'import android.view.ViewGroup;',
    'import android.widget.FrameLayout;',
    'import com.unity3d.ads.IUnityAdsInitializationListener;',
    'import com.unity3d.ads.IUnityAdsLoadListener;',
    'import com.unity3d.ads.IUnityAdsShowListener;',
    'import com.unity3d.ads.UnityAds;',
    'import com.unity3d.ads.UnityAdsShowOptions;',
    'import com.unity3d.services.banners.BannerErrorInfo;',
    'import com.unity3d.services.banners.BannerView;',
    'import com.unity3d.services.banners.UnityBannerSize;',
]
missing = [i for i in imports if i not in src]
if missing:
    m = list(re.finditer(r'^import .*;$', src, re.M))
    if not m:
        print('❌ لا واردات في BubbleOverlayPlugin.java'); sys.exit(1)
    at = m[-1].end()
    src = src[:at] + '\n' + '\n'.join(missing) + src[at:]

methods = r'''
    // ════════════════════════════════════════════════════════════════
    // Unity Ads المباشر — لأجهزة بلا GMS
    // (أُضيف عبر android-patches/apply-unity-direct.sh)
    // ════════════════════════════════════════════════════════════════

    /** ارتفاع بانر Unity القياسي بوحدات dp — يطابق 1 CSS px في WebView. */
    private static final int UNITY_BANNER_DP = 50;

    private boolean unityReady = false;
    private boolean unityInitInFlight = false;
    private boolean unityPrivacyApplied = false;
    private BannerView unityBanner = null;
    private FrameLayout unityBannerHost = null;

    /**
     * يضبط إشارة خصوصية متحفّظة على Unity، بعد التهيئة مباشرةً.
     *
     * ⚠️ لماذا هذا لازم: على جهاز بلا GMS لا يوجد UMP، فلا نموذج موافقة
     * يُعرض ولا جغرافيا تُحدَّد. ومستخدمٌ أوروبي على جهاز Huawei يبقى
     * أوروبياً. فإمّا أن نجمع موافقةً (ولا سبيل)، أو نطلب إعلانات غير
     * مخصّصة. والثاني هو الصحيح، وثمنه بعضُ سعر الألف لا أكثر.
     *
     * ⚠️ ولماذا بالانعكاس لا بنداءٍ مباشر: setUserConsent بديلٌ أُدخل
     * في الإصدار 4.19.0، والمشروع مثبَّت على 4.16.6 (أحدث ما يتوافق مع
     * GMA 24.x). فلا يُجزَم بوجوده. وMetaData — الواجهة القديمة — أُعلن
     * إهمالها في 4.19.0 وتُحذف في 5.0.0. فأيُّ نداءٍ مباشر لأحدهما
     * يكسر البناء على نصف الإصدارات. والانعكاس يُجرّب الحديثة ثم يتراجع
     * إلى القديمة، فيعمل على أيّ إصدارٍ يُحلّه Gradle — وGradle قد يرفع
     * الإصدار انتقالياً بلا علمنا.
     *
     * وفشلُ الاثنتين يُسجَّل في unityPrivacyApplied ولا يُوقف شيئاً:
     * إعلانٌ غير مضبوط الخصوصية خيرٌ من تطبيقٍ لا يُقلع.
     */
    private void applyUnityPrivacyConservative() {
        boolean done = false;
        // 1) الواجهة المطبوعة الحديثة (4.19.0+)
        try {
            UnityAds.class.getMethod("setUserConsent", boolean.class)
                .invoke(null, Boolean.FALSE);
            done = true;
        } catch (Throwable ignored) { }
        try {
            UnityAds.class.getMethod("setNonBehavioral", boolean.class)
                .invoke(null, Boolean.TRUE);
            done = true;
        } catch (Throwable ignored) { }
        // 2) الواجهة القديمة MetaData (ما قبل 4.19.0)
        if (!done) {
            try {
                Class<?> md = Class.forName("com.unity3d.ads.metadata.MetaData");
                Object o = md.getConstructor(android.content.Context.class)
                             .newInstance(getContext().getApplicationContext());
                java.lang.reflect.Method set =
                    md.getMethod("set", String.class, Object.class);
                set.invoke(o, "gdpr.consent", Boolean.FALSE);
                set.invoke(o, "user.nonBehavioral", Boolean.TRUE);
                md.getMethod("commit").invoke(o);
                done = true;
            } catch (Throwable ignored) { }
        }
        unityPrivacyApplied = done;
    }

    /**
     * يُنشئ مستمع البانر بوكيل انعكاسي (Proxy) لا بصفٍّ مجهول.
     *
     * ⚠️ السبب دفعتُ ثمنه ببناءٍ فاشل:
     *   BannerView.IListener في الإصدار المثبَّت (4.16.6) يُعلن
     *   onBannerShown(BannerView) — وهي غير مذكورة في وثائق 4.18.0 التي
     *   بنيتُ عليها. والصفُّ المجهول يجب أن يُنفّذ **كل** دوال الواجهة
     *   وإلا فشل التصريف.
     *
     *   وjavac يذكر دالةً واحدة في رسالته ولو غابت عدّة. فكل محاولةٍ
     *   تكشف واحدة فقط، وكل محاولة دورةُ بناءٍ كاملة. ووثائق Unity لا
     *   تُعطي القائمة الكاملة لهذا الإصدار: صفحة 4.20 تُعلن الواجهة
     *   مهجورة وتصف بديلها (BannerLoadListener وBannerShowListener)
     *   بأسماءٍ مختلفة تماماً.
     *
     * فالوكيل يُنفّذ الواجهة أيّاً كان عدد دوالها — في هذا الإصدار، وفي
     * أيّ إصدارٍ يرفعه Gradle انتقالياً بعد اليوم. نلتقط ما يعنينا
     * بالاسم، ونتجاهل الباقي بسلام.
     *
     * والثمن: لا فحص أنواع وقت التصريف. فلو أعادت Unity تسمية
     * onBannerLoaded لتوقّف البثّ بصمت. ولهذا نلتقط اسمين لا أكثر،
     * وكلاهما ثابتٌ منذ الإصدار 3.
     */
    private BannerView.IListener makeUnityBannerListener() {
        return (BannerView.IListener) java.lang.reflect.Proxy.newProxyInstance(
            BannerView.IListener.class.getClassLoader(),
            new Class<?>[] { BannerView.IListener.class },
            (proxy, method, args) -> {
                try {
                    String n = method.getName();
                    if ("onBannerLoaded".equals(n)) {
                        emitUnityBannerHeight(UNITY_BANNER_DP);
                    } else if ("onBannerFailedToLoad".equals(n)) {
                        // لا إعلان ⇒ لا مساحة محجوزة. والفراغ المحجوز
                        // لإعلانٍ غائب يُبعد الأزرار عن مواضعها بلا مقابل.
                        // والإزالة عملُ واجهة، فتجري على خيطها.
                        final Activity a = getActivity();
                        if (a != null) {
                            a.runOnUiThread(new Runnable() {
                                @Override public void run() {
                                    try { removeUnityBannerInternal(); } catch (Throwable ignored) { }
                                }
                            });
                        }
                        emitUnityBannerHeight(0);
                    }
                    // onBannerShown، onBannerClick، onBannerLeftApplication،
                    // وأيّ دالةٍ تُضيفها Unity لاحقاً: لا شأن لنا بها.
                } catch (Throwable ignored) { /* لا نُسقط نداءً من المكتبة */ }

                // دوال هذه الواجهة كلها void، فnull هو الجواب الصحيح.
                // والفرعان الآخران احتياطٌ لو أُضيفت دالةٌ غير ذلك.
                Class<?> rt = method.getReturnType();
                if (rt == boolean.class) return Boolean.FALSE;
                if (rt.isPrimitive() && rt != void.class) return 0;
                return null;
            });
    }

    /** يُبلّغ JS بارتفاع البانر. صفرٌ يعني «لا بانر» فيستعيد التخطيط مساحته. */
    private void emitUnityBannerHeight(int dp) {
        try {
            JSObject ev = new JSObject();
            ev.put("height", dp);
            notifyListeners("unityBannerHeight", ev);
        } catch (Throwable ignored) { /* الإبلاغ ليس حرجاً */ }
    }

    /**
     * يُهيّئ Unity Ads. آمنٌ للاستدعاء مراراً.
     *
     * لا يُرفَض النداء أبداً: الفشل يعود حقلَ error، لأن JS يُعامل
     * الرفض والفشل الصريح سواءً، وجوابٌ يحمل سببه أنفع من استثناء.
     */
    @PluginMethod
    public void unityInit(final PluginCall call) {
        final String gameId = call.getString("gameId", "");
        final boolean testMode = Boolean.TRUE.equals(call.getBoolean("testMode", false));
        final JSObject ret = new JSObject();

        if (gameId == null || gameId.isEmpty()) {
            ret.put("ready", false);
            ret.put("error", "gameId فارغ");
            call.resolve(ret);
            return;
        }
        if (unityReady) {
            ret.put("ready", true);
            ret.put("error", JSObject.NULL);
            call.resolve(ret);
            return;
        }
        if (unityInitInFlight) {
            // تهيئةٌ جارية. لا ننتظرها ولا نُطلق ثانية: نُجيب بما نعرف.
            ret.put("ready", false);
            ret.put("error", "التهيئة جارية");
            call.resolve(ret);
            return;
        }

        final Activity activity = getActivity();
        if (activity == null) {
            ret.put("ready", false);
            ret.put("error", "لا Activity");
            call.resolve(ret);
            return;
        }

        unityInitInFlight = true;
        try {
            UnityAds.initialize(getContext().getApplicationContext(), gameId, testMode,
                new IUnityAdsInitializationListener() {
                    @Override public void onInitializationComplete() {
                        unityReady = true;
                        unityInitInFlight = false;
                        applyUnityPrivacyConservative();
                        JSObject ok = new JSObject();
                        ok.put("ready", true);
                        ok.put("privacyApplied", unityPrivacyApplied);
                        ok.put("error", JSObject.NULL);
                        try { call.resolve(ok); } catch (Throwable ignored) { }
                    }
                    @Override public void onInitializationFailed(
                            UnityAds.UnityAdsInitializationError error, String message) {
                        unityReady = false;
                        unityInitInFlight = false;
                        JSObject bad = new JSObject();
                        bad.put("ready", false);
                        bad.put("error", String.valueOf(error) + ": " + message);
                        try { call.resolve(bad); } catch (Throwable ignored) { }
                    }
                });
        } catch (Throwable t) {
            unityInitInFlight = false;
            ret.put("ready", false);
            ret.put("error", String.valueOf(t));
            call.resolve(ret);
        }
    }

    /**
     * يعرض بانر Unity أسفل الشاشة.
     *
     * الموضع: FrameLayout يُضاف إلى android.R.id.content، بمحاذاة سفلى،
     * وحشوةٍ سفلية بمقدار إدراج أشرطة النظام — لأن النشاط حافة-إلى-حافة
     * فعرضُه يمتدّ خلف شريط التنقّل. وبلا هذه الحشوة يُقتطع نصف البانر.
     *
     * عند الفشل: يُزال المُضيف ويُبلَّغ ارتفاعٌ صفر، فلا يبقى فراغٌ محجوز
     * لإعلانٍ لم يأتِ — وهذا ما يحمي أزرارك من التغطية.
     */
    @PluginMethod
    public void unityShowBanner(final PluginCall call) {
        final String placementId = call.getString("placementId", "");
        final JSObject ret = new JSObject();
        ret.put("shown", false);
        ret.put("height", 0);
        ret.put("error", JSObject.NULL);

        if (!unityReady) {
            ret.put("error", "Unity غير مُهيّأة");
            call.resolve(ret);
            return;
        }
        final Activity activity = getActivity();
        if (activity == null || placementId == null || placementId.isEmpty()) {
            ret.put("error", "لا Activity أو placementId فارغ");
            call.resolve(ret);
            return;
        }

        activity.runOnUiThread(new Runnable() {
            @Override public void run() {
                try {
                    removeUnityBannerInternal();

                    View content = activity.findViewById(android.R.id.content);
                    if (!(content instanceof ViewGroup)) {
                        ret.put("error", "جذر العرض غير صالح");
                        call.resolve(ret);
                        return;
                    }

                    unityBannerHost = new FrameLayout(activity);
                    FrameLayout.LayoutParams lp = new FrameLayout.LayoutParams(
                        FrameLayout.LayoutParams.MATCH_PARENT,
                        FrameLayout.LayoutParams.WRAP_CONTENT,
                        Gravity.BOTTOM | Gravity.CENTER_HORIZONTAL);
                    unityBannerHost.setLayoutParams(lp);

                    // حشوة الأمان السفلية — انظر الشرح في رأس السكربت.
                    int bottomInset = 0;
                    try {
                        android.view.WindowInsets wi = content.getRootWindowInsets();
                        if (wi != null) {
                            if (Build.VERSION.SDK_INT >= 30) {
                                bottomInset = wi.getInsets(
                                    android.view.WindowInsets.Type.systemBars()).bottom;
                            } else {
                                bottomInset = wi.getSystemWindowInsetBottom();
                            }
                        }
                    } catch (Throwable ignored) { /* بلا حشوة خيرٌ من انهيار */ }
                    unityBannerHost.setPadding(0, 0, 0, bottomInset);

                    ((ViewGroup) content).addView(unityBannerHost);

                    unityBanner = new BannerView(activity, placementId,
                        new UnityBannerSize(320, UNITY_BANNER_DP));
                    unityBanner.setListener(makeUnityBannerListener());

                    unityBannerHost.addView(unityBanner);
                    unityBanner.load();

                    ret.put("shown", true);
                    ret.put("height", UNITY_BANNER_DP);
                    call.resolve(ret);
                } catch (Throwable t) {
                    try { removeUnityBannerInternal(); } catch (Throwable ignored) { }
                    emitUnityBannerHeight(0);
                    ret.put("error", String.valueOf(t));
                    call.resolve(ret);
                }
            }
        });
    }

    /** يُخفي البانر ويُبقيه محمّلاً. */
    @PluginMethod
    public void unityHideBanner(final PluginCall call) {
        final Activity activity = getActivity();
        if (activity == null) { call.resolve(); return; }
        activity.runOnUiThread(new Runnable() {
            @Override public void run() {
                try {
                    if (unityBannerHost != null) unityBannerHost.setVisibility(View.GONE);
                } catch (Throwable ignored) { }
                emitUnityBannerHeight(0);
                call.resolve();
            }
        });
    }

    /** يُعيد إظهار بانرٍ مُخفى، بلا طلب إعلان جديد. */
    @PluginMethod
    public void unityResumeBanner(final PluginCall call) {
        final Activity activity = getActivity();
        if (activity == null) { call.resolve(); return; }
        activity.runOnUiThread(new Runnable() {
            @Override public void run() {
                boolean ok = false;
                try {
                    if (unityBannerHost != null && unityBanner != null) {
                        unityBannerHost.setVisibility(View.VISIBLE);
                        ok = true;
                    }
                } catch (Throwable ignored) { }
                emitUnityBannerHeight(ok ? UNITY_BANNER_DP : 0);
                JSObject ret = new JSObject();
                ret.put("shown", ok);
                call.resolve(ret);
            }
        });
    }

    /** يُزيل البانر نهائياً ويُحرّر مساحته. */
    @PluginMethod
    public void unityRemoveBanner(final PluginCall call) {
        final Activity activity = getActivity();
        if (activity == null) { call.resolve(); return; }
        activity.runOnUiThread(new Runnable() {
            @Override public void run() {
                try { removeUnityBannerInternal(); } catch (Throwable ignored) { }
                emitUnityBannerHeight(0);
                call.resolve();
            }
        });
    }

    /**
     * الإزالة الفعلية. تُستدعى من خيط الواجهة وحده.
     *
     * نتبع ما توثّقه Unity: إزالة العروض وتصفير المراجع. ولا نُنادي
     * destroy() لأنها غير موثَّقة في هذا الإصدار، ونداءُ ما ليس موثَّقاً
     * يُفشل التصريف أو يتغيّر بلا إشعار.
     */
    private void removeUnityBannerInternal() {
        if (unityBannerHost != null) {
            try { unityBannerHost.removeAllViews(); } catch (Throwable ignored) { }
            try {
                ViewGroup parent = (ViewGroup) unityBannerHost.getParent();
                if (parent != null) parent.removeView(unityBannerHost);
            } catch (Throwable ignored) { }
        }
        unityBanner = null;
        unityBannerHost = null;
    }

    /**
     * يُحمّل إعلاناً بينياً ويعرضه.
     *
     * بلا مخاوف تخطيط: البيني يأخذ الشاشة كاملة ثم ينصرف. ولهذا كان
     * أقلّ أجزاء هذا المسار خطراً.
     */
    @PluginMethod
    public void unityShowInterstitial(final PluginCall call) {
        final String placementId = call.getString("placementId", "");
        final JSObject ret = new JSObject();
        ret.put("shown", false);
        ret.put("error", JSObject.NULL);

        if (!unityReady) { ret.put("error", "Unity غير مُهيّأة"); call.resolve(ret); return; }
        final Activity activity = getActivity();
        if (activity == null || placementId == null || placementId.isEmpty()) {
            ret.put("error", "لا Activity أو placementId فارغ");
            call.resolve(ret);
            return;
        }

        try {
            UnityAds.load(placementId, new IUnityAdsLoadListener() {
                @Override public void onUnityAdsAdLoaded(String pid) {
                    try {
                        UnityAds.show(activity, pid, new UnityAdsShowOptions(),
                            new IUnityAdsShowListener() {
                                @Override public void onUnityAdsShowFailure(
                                        String p, UnityAds.UnityAdsShowError e, String m) {
                                    JSObject bad = new JSObject();
                                    bad.put("shown", false);
                                    bad.put("error", String.valueOf(e) + ": " + m);
                                    try { call.resolve(bad); } catch (Throwable ignored) { }
                                }
                                @Override public void onUnityAdsShowStart(String p) {
                                    JSObject ok = new JSObject();
                                    ok.put("shown", true);
                                    ok.put("error", JSObject.NULL);
                                    try { call.resolve(ok); } catch (Throwable ignored) { }
                                }
                                @Override public void onUnityAdsShowClick(String p) { }
                                @Override public void onUnityAdsShowComplete(
                                        String p, UnityAds.UnityAdsShowCompletionState s) { }
                            });
                    } catch (Throwable t) {
                        JSObject bad = new JSObject();
                        bad.put("shown", false);
                        bad.put("error", String.valueOf(t));
                        try { call.resolve(bad); } catch (Throwable ignored) { }
                    }
                }
                @Override public void onUnityAdsFailedToLoad(
                        String pid, UnityAds.UnityAdsLoadError e, String m) {
                    JSObject bad = new JSObject();
                    bad.put("shown", false);
                    bad.put("error", String.valueOf(e) + ": " + m);
                    try { call.resolve(bad); } catch (Throwable ignored) { }
                }
            });
        } catch (Throwable t) {
            ret.put("error", String.valueOf(t));
            call.resolve(ret);
        }
    }
'''

close = src.rstrip().rfind('}')
if close == -1:
    print('❌ لم يُعثر على نهاية الصف'); sys.exit(1)
src = src[:close] + methods + '\n}' + src[close + 1:].lstrip('}')

with open(path, 'w', encoding='utf-8') as f:
    f.write(src)
print('✅ خمس دوال Unity أُضيفت إلى BubbleOverlayPlugin.java')
PYEOF
[ $? -ne 0 ] && exit 1

# ── تحقّق ─────────────────────────────────────────────────────────
FAIL=0
for sym in unityInit unityShowBanner unityHideBanner unityResumeBanner \
           unityRemoveBanner unityShowInterstitial removeUnityBannerInternal \
           emitUnityBannerHeight UnityBannerSize BannerErrorInfo; do
  grep -q "$sym" "$PLUGIN" || { echo "❌ $sym غير موجود"; FAIL=1; }
done

# حشوة الأمان لا بدّ أن تُطبَّق فعلاً — وجودُ الاستيراد لا يكفي
grep -q "setPadding(0, 0, 0, bottomInset)" "$PLUGIN" \
  || { echo "❌ حشوة الأمان السفلية غير مطبَّقة"; FAIL=1; }
# لا نُمرّر سياق التطبيق كـActivity (خطأ مثال Unity الرسمي)
grep -q "(Activity)getApplicationContext()" "$PLUGIN" \
  && { echo "❌ (Activity)getApplicationContext() موجود — يرمي ClassCastException"; FAIL=1; }
# الإزالة عند الفشل
grep -q "emitUnityBannerHeight(0)" "$PLUGIN" \
  || { echo "❌ لا يُبلَّغ ارتفاع صفر عند الفشل — سيبقى فراغ محجوز"; FAIL=1; }

OPEN=$(tr -cd '{' < "$PLUGIN" | wc -c); CLOSE=$(tr -cd '}' < "$PLUGIN" | wc -c)
[ "$OPEN" -eq "$CLOSE" ] || { echo "❌ أقواس غير متوازنة: {=$OPEN، }=$CLOSE"; FAIL=1; }

PM=$(grep -c "@PluginMethod" "$PLUGIN")
[ "$PM" -ge 7 ] || { echo "❌ @PluginMethod = $PM (المتوقَّع 7 على الأقل)"; FAIL=1; }

[ "$FAIL" -ne 0 ] && { echo "   للطوارئ: DISABLE_UNITY_DIRECT=1"; exit 1; }

echo "✅ مسار Unity المباشر مطبَّق ومُتحقَّق منه ({ $OPEN = } $CLOSE، @PluginMethod × $PM)"
