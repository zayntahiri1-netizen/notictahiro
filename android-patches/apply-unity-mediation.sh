#!/bin/bash
# ============================================================
# apply-unity-mediation.sh
# ------------------------------------------------------------
# 1) يُضيف وسيط Unity Ads إلى مزاد AdMob (مسار GMS).
# 2) يُضيف فحص توفّر خدمات Google Play، ويُعرّضه لـJavaScript.
# ------------------------------------------------------------
# ⚠️ النسخ ليست اختياراً حراً — اخترتُها من سجلّ التغييرات الرسمي:
#
#   مشروعك على GMA SDK 24.0.0 (يأتي مع @capacitor-community/admob،
#   وapply-admob.sh يُزيل أي تثبيت يدوي لـplay-services-ads).
#
#   وأحدث محوّل Unity مبنيّ ومُختبَر مع GMA 24.x هو **4.16.6.0**
#   (مع Unity Ads SDK 4.16.6). والمحوّلات 4.19–4.22 التي تعرضها
#   وثائق Google اليوم مبنيّة على GMA 25.4/25.5 — فتركيبها على 24.0.0
#   يرفع GMA انتقالياً إلى 25 ويكسر الملحق.
#
#   وUnity Ads SDK يجب أن يُضاف **صريحاً**: أُزيل من حزمة المحوّل في
#   الإصدار 3.6.2.0، فمن يعتمد على وصوله انتقالياً يبني بلا مكتبة.
#
# ⚠️ هذا السكربت يُعدّ مسار GMS وحده. والمسار المباشر لأجهزة HMS
#    (بانر وإعلان بيني من Unity بلا وسيط) **لم يُنفَّذ بعد** — انظر
#    الملاحظة في آخر الملف.
#
# 🔌 مفتاح طوارئ: DISABLE_UNITY_ADS=1 يُلغي السكربت كاملاً.
# ============================================================
set -u

if [ "${DISABLE_UNITY_ADS:-0}" = "1" ]; then
  echo "⏭️  DISABLE_UNITY_ADS=1 — تخطّي وسيط Unity"
  exit 0
fi

ADAPTER_VER="4.16.6.0"
UNITY_VER="4.16.6"

GRADLE="android/app/build.gradle"
MANIFEST="android/app/src/main/AndroidManifest.xml"
PLUGIN=$(find android/app/src/main/java -name BubbleOverlayPlugin.java 2>/dev/null | head -1)

[ -f "$GRADLE" ]   || { echo "❌ $GRADLE غير موجود"; exit 1; }
[ -f "$MANIFEST" ] || { echo "❌ $MANIFEST غير موجود"; exit 1; }
if [ -z "$PLUGIN" ]; then
  echo "❌ BubbleOverlayPlugin.java غير موجود — يجب تشغيل apply-bubble-overlay.sh قبله"
  exit 1
fi

# ── 1) التبعيتان ──────────────────────────────────────────────────
python3 -I - "$GRADLE" "$ADAPTER_VER" "$UNITY_VER" <<'PYEOF'
import re, sys
path, adapter, unity = sys.argv[1], sys.argv[2], sys.argv[3]
with open(path, encoding='utf-8') as f:
    content = f.read()

if 'com.google.ads.mediation:unity' in content:
    print('ℹ️  وسيط Unity موجود مسبقاً — لا تغيير')
    sys.exit(0)

dep = f"""
    // ── وسيط Unity Ads (أُضيف عبر apply-unity-mediation.sh) ─────────
    // المحوّل يُحمَّل بالانعكاس وقت التشغيل، فقواعد R8 في
    // proguard-notic.pro ضرورية وإلا حُذف بلا خطأ بناء.
    implementation 'com.google.ads.mediation:unity:{adapter}'
    implementation 'com.unity3d.ads:unity-ads:{unity}'
"""

if 'dependencies {' not in content:
    print('❌ لا كتلة dependencies { } في build.gradle'); sys.exit(1)

content = re.sub(r'(dependencies\s*\{)', r'\1' + dep, content, count=1)
with open(path, 'w', encoding='utf-8') as f:
    f.write(content)
print(f'✅ أُضيف المحوّل {adapter} ومكتبة Unity {unity}')
PYEOF
[ $? -ne 0 ] && exit 1

# ── 2) فحص GMS داخل BubbleOverlayPlugin.java ──────────────────────
# ولمَ هنا لا في ملحق مستقلّ: كل ملحق جديد يحتاج registerPlugin في
# MainActivity، وMainActivity يُعيد كتابته apply-bubble-overlay.sh فيمحو
# أي تسجيل في مكان آخر. نفس السابقة التي اتّبعها apply-share-target.sh
# وapply-age-signals.sh.
python3 -I - "$PLUGIN" <<'PYEOF'
import re, sys
path = sys.argv[1]
with open(path, encoding='utf-8') as f:
    src = f.read()

if 'public void checkGms' in src:
    print('ℹ️  فحص GMS موجود مسبقاً — لا تغيير')
    sys.exit(0)

imports = [
    'import com.google.android.gms.common.ConnectionResult;',
    'import com.google.android.gms.common.GoogleApiAvailability;',
]
missing = [i for i in imports if i not in src]
if missing:
    m = list(re.finditer(r'^import .*;$', src, re.M))
    if not m:
        print('❌ لا واردات في BubbleOverlayPlugin.java'); sys.exit(1)
    at = m[-1].end()
    src = src[:at] + '\n' + '\n'.join(missing) + src[at:]

method = r'''
    // ════════════════════════════════════════════════════════════════
    // فحص خدمات Google Play (أُضيف عبر apply-unity-mediation.sh)
    // ════════════════════════════════════════════════════════════════

    /**
     * هل خدمات Google Play متوفّرة على هذا الجهاز؟
     *
     * أجهزة Huawei من Mate 30 (2019) وما بعدها تُشحَن بلا GMS. وعليها
     * تفشل تهيئة AdMob بعد انتظارٍ طويل: ثماني ثوانٍ لمهلة الموافقة،
     * ثم محاولات تهيئة بمهلة عشر ثوانٍ لكلٍّ منها. أي نحو ثماني عشرة
     * ثانية من انتظارٍ لا يُنتج إعلاناً واحداً، في كل إقلاع.
     *
     * فمعرفةُ ذلك مقدَّماً تُوفّر هذا الانتظار كلَّه، وتفتح مساراً
     * بديلاً للإعلانات لاحقاً.
     *
     * لا يُرفَض النداء أبداً: غياب الصنف نفسه (لو حذفه R8، أو لم تُوجد
     * المكتبة) يُلتقَط بـThrowable ويعود جواباً لا استثناءً.
     */
    @PluginMethod
    public void checkGms(PluginCall call) {
        JSObject ret = new JSObject();
        ret.put("available", false);
        ret.put("status", -1);
        ret.put("error", JSObject.NULL);
        try {
            int status = GoogleApiAvailability.getInstance()
                .isGooglePlayServicesAvailable(getContext());
            ret.put("status", status);
            ret.put("available", status == ConnectionResult.SUCCESS);
        } catch (Throwable t) {
            // Throwable لا Exception: الغياب يأتي NoClassDefFoundError،
            // وهو Error لا Exception، فـcatch (Exception) يفوّته.
            ret.put("error", String.valueOf(t));
        }
        call.resolve(ret);
    }
'''

close = src.rstrip().rfind('}')
if close == -1:
    print('❌ لم يُعثر على نهاية الصف'); sys.exit(1)
src = src[:close] + method + '\n}' + src[close + 1:].lstrip('}')

with open(path, 'w', encoding='utf-8') as f:
    f.write(src)
print('✅ checkGms أُضيفت إلى BubbleOverlayPlugin.java')
PYEOF
[ $? -ne 0 ] && exit 1

# ── 3) تحقّق من المانيفست — بلا تغيير أي قيمة ─────────────────────
#
# ⚠️ درسٌ دفعتُ ثمنه ببناءٍ فاشل، مكتوبٌ هنا كي لا يُعاد:
#
#   كان هذا الحارس يطلب ACCESS_NETWORK_STATE في مانيفست المصدر ويُفشل
#   البناء إن غابت. وقد غابت فعلاً — وفشل البناء — لسببين:
#
#   1) apply-admob.sh يفحص INTERNET أولاً، فإن وجدها تخطّى الكتلة كلها.
#      وقالب Capacitor يحتوي INTERNET أصلاً. فالإذنان الآخران في تلك
#      الكتلة لا يُضافان قطّ، ورسالتها «✅ INTERNET موجودة» تُوحي بغير ذلك.
#
#   2) وهذا لا يضرّ، لأن ACCESS_NETWORK_STATE تصل عبر **دمج المانيفست**
#      من مكتبة play-services-ads وقت البناء. وتدقيق الحزمة المبنيّة
#      أثبت وجودها في APK فعلاً.
#
#   أي أن الحارس كان يفحص **الملف الخطأ**: مانيفست المصدر لا المدموج.
#   والمدموج وحده هو الحقيقة، ولا يُقرأ إلا من الحزمة بعد بنائها —
#   وذلك ما تفعله خطوة check-permissions.sh لا هذه.
#
# فINTERNET وحدها تبقى شرطاً صارماً (قالب Capacitor يضعها، وغيابها يعني
# خللاً أعمق)، وما يأتي بالدمج يُذكَر ولا يُفشِل.
FAIL=0
grep -q "android.permission.INTERNET" "$MANIFEST" \
  || { echo "❌ إذن INTERNET مفقود من المانيفست"; FAIL=1; }

if grep -q "android.permission.ACCESS_NETWORK_STATE" "$MANIFEST"; then
  echo "✅ ACCESS_NETWORK_STATE في مانيفست المصدر"
else
  echo "ℹ️  ACCESS_NETWORK_STATE ليست في مانيفست المصدر — تصل بدمج"
  echo "   مكتبة play-services-ads. الحقيقة في المانيفست المدموج،"
  echo "   وتقرؤها خطوة Verify merged manifest permissions من الحزمة."
fi
if grep -q 'com.google.android.gms.ads.APPLICATION_ID' "$MANIFEST"; then
  APPID=$(grep -A2 'gms.ads.APPLICATION_ID' "$MANIFEST" | grep -oP 'ca-app-pub-[0-9]+~[0-9]+' | head -1)
  if [ -n "$APPID" ]; then
    echo "✅ APPLICATION_ID موجود: $APPID (لم يُمَسّ)"
  else
    echo "⚠️  وسم APPLICATION_ID موجود لكن قيمته غير مقروءة — راجِعها يدوياً"
  fi
else
  echo "❌ وسم com.google.android.gms.ads.APPLICATION_ID مفقود"; FAIL=1
fi

# ── 4) تحقّق من التبعيات وقواعد R8 ────────────────────────────────
grep -q "com.google.ads.mediation:unity:$ADAPTER_VER" "$GRADLE" \
  || { echo "❌ المحوّل غير موجود في build.gradle"; FAIL=1; }
grep -q "com.unity3d.ads:unity-ads:$UNITY_VER" "$GRADLE" \
  || { echo "❌ مكتبة Unity غير موجودة في build.gradle"; FAIL=1; }
grep -q "checkGms" "$PLUGIN" \
  || { echo "❌ checkGms غير موجودة في البرنامج المساعد"; FAIL=1; }

# قواعد R8 نفحصها في ملف **المستودع** لا في النسخة المولَّدة: فالمولَّدة
# لا توجد حتى يُشغَّل apply-r8.sh، وقد يُشغَّل قبل هذا السكربت أو بعده.
# أما ملف المستودع فهو المصدر، وموجودٌ دائماً.
RULES="android-patches/proguard-notic.pro"
if [ -f "$RULES" ]; then
  for k in "com.unity3d.ads" "com.google.ads.mediation.unity" "GoogleApiAvailability"; do
    grep -q "$k" "$RULES" || { echo "❌ قاعدة R8 لـ$k مفقودة — الوسيط سيُحذف بصمت"; FAIL=1; }
  done
else
  echo "❌ $RULES مفقود من المستودع"; FAIL=1
fi

# توازن الأقواس: الإدراج قبل القوس الأخير عملية هشّة.
OPEN=$(tr -cd '{' < "$PLUGIN" | wc -c); CLOSE=$(tr -cd '}' < "$PLUGIN" | wc -c)
[ "$OPEN" -eq "$CLOSE" ] || { echo "❌ أقواس غير متوازنة: {=$OPEN، }=$CLOSE"; FAIL=1; }

[ "$FAIL" -ne 0 ] && { echo "   للطوارئ: DISABLE_UNITY_ADS=1"; exit 1; }

echo "✅ وسيط Unity $ADAPTER_VER + مكتبة $UNITY_VER + فحص GMS — مطبَّق ومُتحقَّق منه"

# ============================================================
# ما لم يُنفَّذ بعد — بصراحة
# ------------------------------------------------------------
# المسار المباشر لأجهزة بلا GMS (Game ID 800486624، والموضعان
# BP_Banner_Android وBP_Interstitial_Android) غير مُنفَّذ هنا.
#
# السبب أن بانر Unity الأصلي يحتاج BannerView مُضافاً إلى شجرة عرض
# النشاط، بوضعٍ أسفل الشاشة يحترم المساحات الآمنة ولا يغطّي أزراراً —
# وهذا كودُ واجهةٍ أصليٌّ لا يمكن تصريفه ولا رؤيته من هنا، وتطبيقك
# منشورٌ على مئات الأجهزة. والمسار الحالي يُفيد **كل** مستخدمي GMS
# فوراً بلا سطر واجهة واحد.
#
# الخطوة التالية: بعد أن يُثبت هذا البناء نجاحه، يُنفَّذ المسار المباشر
# في سكربت مستقلّ (apply-unity-direct.sh) ويُختبَر على جهاز Huawei
# حقيقي — فهو المُحكِّم الوحيد في كود عرض البانر.
# ============================================================
