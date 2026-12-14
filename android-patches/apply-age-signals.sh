#!/bin/bash
# ============================================================
# apply-age-signals.sh
# ------------------------------------------------------------
# تكامل Play Age Signals API (الإصدار 0.0.6) + ضبط العمر في AdMob.
# ------------------------------------------------------------
# لماذا:
#   • AB 1043 (كاليفورنيا) وDigital ECA (البرازيل) يسريان 1 يناير 2027،
#     وGoogle تُرجع نطاق العمر في المنطقتين «على أساس إلزامي» منه.
#   • الجمهور المستهدف المعلَن لهذا التطبيق: 13–15 و16–17 و18+ — أي أن
#     المراهقين جمهورٌ مقصود، فالإشارة تنفعه لا تُثقله.
#   • وكان الكود يُمرّر tagForUnderAgeOfConsent=false لكل مستخدم في كل
#     منطقة ثابتاً، ولا يضبط سقفاً لتصنيف محتوى الإعلانات إطلاقاً —
#     بينما تصنيف التطبيق في Play «جميع الأعمار / 3+».
#
# ⚠️ لا ملحق Capacitor جديد — وهذا قرار تفرضه بنية المشروع:
#     كل ملحق جديد يحتاج registerPlugin في MainActivity، وMainActivity
#     يُعيد كتابته apply-bubble-overlay.sh فيمحو أي تسجيل في مكان آخر.
#     وقد اصطدم apply-share-target.sh بهذا فاختار إضافة دالته إلى
#     BubbleOverlayPlugin القائم. نتبع السابقة نفسها.
#
# ⚠️ الترتيب حرج: يجب أن يُشغَّل **بعد** apply-bubble-overlay.sh
#     (يكتب BubbleOverlayPlugin.java) و**بعد** apply-share-target.sh
#     (يُعدّله). وبعد apply-admob.sh لأننا نستعمل MobileAds.
#
# 🔌 مفتاح طوارئ: DISABLE_AGE_SIGNALS=1 يُلغي السكربت كاملاً، فيعود
#     البناء إلى سلوك 1.11.2 حرفياً. سبب وجوده: هذه أول مرة تُجمَّع
#     هذه الطبقة الأصلية، وCI هو أول مُصرِّف حقيقي لها. فإن فشل
#     التصريف، تشغيلٌ واحد بهذا المتغيّر يُعيدك إلى بناء يعمل.
# ============================================================
set -u

if [ "${DISABLE_AGE_SIGNALS:-0}" = "1" ]; then
  echo "⏭️  DISABLE_AGE_SIGNALS=1 — تخطّي تكامل إشارات العمر"
  exit 0
fi

if [ ! -d "android" ]; then
  echo "❌ android/ غير موجود. شغّل: npx cap add android"
  exit 1
fi

GRADLE="android/app/build.gradle"
PLUGIN=$(find android/app/src/main/java -name BubbleOverlayPlugin.java 2>/dev/null | head -1)

[ -f "$GRADLE" ] || { echo "❌ $GRADLE غير موجود"; exit 1; }
if [ -z "$PLUGIN" ]; then
  echo "❌ BubbleOverlayPlugin.java غير موجود."
  echo "   يجب أن يُشغَّل apply-bubble-overlay.sh قبل هذا السكربت."
  exit 1
fi

# ── 1) اعتماد المكتبة الأصلية ─────────────────────────────────────
# الإصدار 0.0.6 هو ما توثّقه Google كالمتاح عالمياً، وهو الذي «سيبدأ
# إرجاع الردود لجميع المستخدمين بحلول 11 ديسمبر 2026».
# الحدّ الأدنى لواجهة التطبيقات في المكتبة 23، وminSdk هنا 24.
python3 -I - "$GRADLE" <<'PYEOF'
import re, sys
path = sys.argv[1]
with open(path, encoding='utf-8') as f:
    content = f.read()

if 'com.google.android.play:age-signals' in content:
    print('ℹ️  اعتماد age-signals موجود مسبقاً — لا تغيير')
    sys.exit(0)

dep = """
    // ── Play Age Signals (أُضيف عبر apply-age-signals.sh) ───────────
    implementation 'com.google.android.play:age-signals:0.0.6'
"""

if 'dependencies {' not in content:
    print('❌ لم يُعثر على كتلة dependencies { } في build.gradle')
    sys.exit(1)

content = re.sub(r'(dependencies\s*\{)', r'\1' + dep, content, count=1)
with open(path, 'w', encoding='utf-8') as f:
    f.write(content)
print('✅ اعتماد com.google.android.play:age-signals:0.0.6 أُضيف')
PYEOF
[ $? -ne 0 ] && exit 1

# ── 2) الدالتان داخل BubbleOverlayPlugin.java ─────────────────────
python3 -I - "$PLUGIN" <<'PYEOF'
import re, sys
path = sys.argv[1]
with open(path, encoding='utf-8') as f:
    src = f.read()

if 'checkAgeSignals' in src:
    print('ℹ️  دالتا إشارات العمر موجودتان مسبقاً — لا تغيير')
    sys.exit(0)

# ── الواردات ──
# لا نستورد نوع Task: واجهته تختلف بين إصدارات Play، وaddOnSuccessListener
# بلامدا يعمل دونه. واستيراد نوعٍ خاطئ يُفشل التصريف بلا فائدة.
imports = [
    'import com.google.android.play.agesignals.AgeSignalsManager;',
    'import com.google.android.play.agesignals.AgeSignalsManagerFactory;',
    'import com.google.android.play.agesignals.AgeSignalsAccessRequest;',
    'import com.google.android.play.agesignals.AgeSignalsRequest;',
    'import com.google.android.play.agesignals.ApplicableAgeFeaturesRequest;',
    'import com.google.android.play.agesignals.model.AgeSignalsStatus;',
    'import com.google.android.play.agesignals.model.ApplicableAgeFeature;',
    'import com.google.android.gms.ads.MobileAds;',
    'import com.google.android.gms.ads.RequestConfiguration;',
    'import android.app.Activity;',
]
missing = [i for i in imports if i not in src]
if missing:
    m = list(re.finditer(r'^import .*;$', src, re.M))
    if not m:
        print('❌ لا واردات في BubbleOverlayPlugin.java — بنية غير متوقّعة')
        sys.exit(1)
    at = m[-1].end()
    src = src[:at] + '\n' + '\n'.join(missing) + src[at:]

# ── الدالتان ──
# نُدرجهما قبل القوس الأخير للصف.
methods = r'''
    // ════════════════════════════════════════════════════════════════
    // Play Age Signals (أُضيف عبر android-patches/apply-age-signals.sh)
    // ════════════════════════════════════════════════════════════════

    /**
     * يقرأ إشارات العمر على ثلاث خطوات، ويُعيد ما وصل إليه دائماً.
     *
     * 1) getApplicableAgeFeatures — هل مشاركة العمر إلزامية لهذا
     *    المستخدم؟ (البرازيل وكاليفورنيا من يناير 2027)
     * 2) requestAgeSignalsAccess — حالة المشاركة. تحتاج Activity لأنها
     *    قد تعرض واجهة من Play، فتجري على خيط الواجهة.
     * 3) checkAgeSignals — الحدّان الفعليان للعمر، إن كانت المشاركة
     *    نشطة (SHARED) فقط.
     *
     * لا يُرفَض النداء أبداً: كل فشل يعود حقلَ error في النتيجة، لأن
     * JS يُعامل الرفض والنجاح الناقص سواءً — وإعادة نتيجة تحمل سببها
     * أنفع من استثناء يُبتلَع.
     */
    @PluginMethod
    public void checkAgeSignals(final PluginCall call) {
        final JSObject out = new JSObject();
        out.put("available", false);
        out.put("mandatorySharing", false);
        out.put("status", "unknown");
        out.put("ageLower", JSObject.NULL);
        out.put("ageUpper", JSObject.NULL);
        out.put("installId", JSObject.NULL);
        out.put("error", JSObject.NULL);

        final Activity activity = getActivity();
        if (activity == null) {
            out.put("error", "no activity");
            call.resolve(out);
            return;
        }

        try {
            final AgeSignalsManager manager =
                AgeSignalsManagerFactory.create(getContext().getApplicationContext());
            out.put("available", true);

            manager.getApplicableAgeFeatures(ApplicableAgeFeaturesRequest.builder().build())
                .addOnSuccessListener(featuresResult -> {
                    try {
                        out.put("mandatorySharing",
                            featuresResult.features().contains(ApplicableAgeFeature.MANDATORY_SHARING));
                    } catch (Throwable ignored) { /* حقل اختياري */ }
                    requestAccessThenRead(manager, activity, call, out);
                })
                .addOnFailureListener(e -> {
                    // المشاركة الإلزامية مجهولة — نتابع، فهي حقل إضافي لا شرط
                    requestAccessThenRead(manager, activity, call, out);
                });
        } catch (Throwable t) {
            out.put("available", false);
            out.put("error", String.valueOf(t));
            call.resolve(out);
        }
    }

    /** الخطوتان 2 و3. تُستدعى من checkAgeSignals وحدها. */
    private void requestAccessThenRead(final AgeSignalsManager manager,
                                       final Activity activity,
                                       final PluginCall call,
                                       final JSObject out) {
        try {
            AgeSignalsAccessRequest accessRequest = AgeSignalsAccessRequest.builder()
                .setActivity(activity)
                .build();

            manager.requestAgeSignalsAccess(accessRequest)
                .addOnSuccessListener(accessResult -> {
                    boolean shared = false;
                    try {
                        Object st = accessResult.ageSignalsStatus();
                        shared = st != null && st.equals(AgeSignalsStatus.SHARED);
                        out.put("status", shared ? "shared"
                            : (st != null && st.equals(AgeSignalsStatus.VERIFICATION_REQUIRED)
                                ? "verification_required" : "not_shared"));
                    } catch (Throwable ignored) { /* نبقى على unknown */ }

                    if (!shared) {
                        call.resolve(out);
                        return;
                    }

                    try {
                        manager.checkAgeSignals(AgeSignalsRequest.builder().build())
                            .addOnSuccessListener(ageResult -> {
                                try {
                                    Integer lower = ageResult.ageLower();
                                    Integer upper = ageResult.ageUpper();
                                    if (lower != null) out.put("ageLower", lower.intValue());
                                    if (upper != null) out.put("ageUpper", upper.intValue());
                                    String iid = ageResult.installId();
                                    if (iid != null) out.put("installId", iid);
                                } catch (Throwable t) {
                                    out.put("error", String.valueOf(t));
                                }
                                call.resolve(out);
                            })
                            .addOnFailureListener(e -> {
                                out.put("error", String.valueOf(e));
                                call.resolve(out);
                            });
                    } catch (Throwable t) {
                        out.put("error", String.valueOf(t));
                        call.resolve(out);
                    }
                })
                .addOnFailureListener(e -> {
                    out.put("error", String.valueOf(e));
                    call.resolve(out);
                });
        } catch (Throwable t) {
            out.put("error", String.valueOf(t));
            call.resolve(out);
        }
    }

    /**
     * يضبط علم «تحت سنّ الموافقة» وسقف تصنيف محتوى الإعلانات على
     * MobileAds مباشرةً.
     *
     * ولمَ هنا لا في خيارات AdMob.initialize من JS: لم يثبُت أن الإضافة
     * المثبَّتة تُتيح هذين العلمين في واجهتها، والطبقة الأصلية تُتيحهما
     * يقيناً ولا تتغيّر بتغيّر الإضافة.
     *
     * ونصّ Google: «يجب أن تكون الإعلانات ملائمة لتصنيف محتوى تطبيقك»
     * — وهذا هو الموضع الذي يُنفّذ ذلك.
     */
    @PluginMethod
    public void setAdRequestConfig(PluginCall call) {
        boolean underAge = Boolean.TRUE.equals(call.getBoolean("underAgeOfConsent", false));
        String rating = call.getString("maxAdContentRating", "G");

        String max;
        if ("MA".equals(rating))      max = RequestConfiguration.MAX_AD_CONTENT_RATING_MA;
        else if ("T".equals(rating))  max = RequestConfiguration.MAX_AD_CONTENT_RATING_T;
        else if ("PG".equals(rating)) max = RequestConfiguration.MAX_AD_CONTENT_RATING_PG;
        else                          max = RequestConfiguration.MAX_AD_CONTENT_RATING_G;

        try {
            RequestConfiguration conf = MobileAds.getRequestConfiguration().toBuilder()
                .setTagForUnderAgeOfConsent(underAge
                    ? RequestConfiguration.TAG_FOR_UNDER_AGE_OF_CONSENT_TRUE
                    : RequestConfiguration.TAG_FOR_UNDER_AGE_OF_CONSENT_FALSE)
                .setMaxAdContentRating(max)
                .build();
            MobileAds.setRequestConfiguration(conf);
            call.resolve();
        } catch (Throwable t) {
            // غير حرج: الإعلانات تعمل، والسقف مضبوط في لوحة AdMob أيضاً.
            call.reject("setRequestConfiguration: " + t);
        }
    }
'''

close = src.rstrip().rfind('}')
if close == -1:
    print('❌ لم يُعثر على نهاية الصف في BubbleOverlayPlugin.java')
    sys.exit(1)
src = src[:close] + methods + '\n}' + src[close + 1:].lstrip('}')

with open(path, 'w', encoding='utf-8') as f:
    f.write(src)
print('✅ checkAgeSignals + setAdRequestConfig أُضيفتا إلى BubbleOverlayPlugin.java')
PYEOF
[ $? -ne 0 ] && exit 1

# ── 3) تحقّق — لا نكتفي بأن السكربت "جرى" ─────────────────────────
FAIL=0
grep -q "com.google.android.play:age-signals:0.0.6" "$GRADLE" \
  || { echo "❌ الاعتماد غير موجود في $GRADLE"; FAIL=1; }
for sym in checkAgeSignals setAdRequestConfig requestAccessThenRead \
           AgeSignalsManagerFactory RequestConfiguration; do
  grep -q "$sym" "$PLUGIN" || { echo "❌ $sym غير موجود في البرنامج المساعد"; FAIL=1; }
done
# توازن الأقواس: الإدراج قبل القوس الأخير عملية هشّة، فنتحقّق منها.
OPEN=$(tr -cd '{' < "$PLUGIN" | wc -c)
CLOSE=$(tr -cd '}' < "$PLUGIN" | wc -c)
if [ "$OPEN" -ne "$CLOSE" ]; then
  echo "❌ الأقواس غير متوازنة: { = $OPEN، } = $CLOSE"
  FAIL=1
fi
# @PluginMethod مرتان جديدتان على الأقل
PM=$(grep -c "@PluginMethod" "$PLUGIN")
[ "$PM" -ge 2 ] || { echo "❌ @PluginMethod = $PM"; FAIL=1; }

[ "$FAIL" -ne 0 ] && { echo "   للطوارئ: DISABLE_AGE_SIGNALS=1 يُعيد البناء إلى سلوك 1.11.2"; exit 1; }

echo "✅ تكامل إشارات العمر مطبَّق ومُتحقَّق منه ({ $OPEN = } $CLOSE، @PluginMethod × $PM)"
