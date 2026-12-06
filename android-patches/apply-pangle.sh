#!/bin/bash
# ============================================================
# apply-pangle.sh
# ------------------------------------------------------------
# يُضيف وسيط Pangle (ByteDance) إلى مزاد AdMob — بالمزايدة داخل
# التطبيق (In-App Bidding) وحدها، بلا أي استدعاء مباشر لمكتبة Pangle.
#
# ⚠️ اختيار النسخة ليس حراً — وهذا أخطر قرار في الملف
# ────────────────────────────────────────────────────────────
#   Gradle يحلّ تعارض الإصدارات باختيار **الأعلى**. فمحوّل وسيط
#   يُعلن في POM الخاص به نسخةً من play-services-ads أحدث مما في
#   المشروع يرفع GMA انتقالياً للجميع — بلا خطأ بناء، وبلا أن
#   يُخطرك أحد.
#
#   وسجلّ تغييرات Google الرسمي يقول:
#     • محوّل Unity 4.16.6.0  → مبنيّ ومُختبَر مع GMA 24.9.0
#     • محوّل Pangle 7.8.5.9.0 → مبنيّ ومُختبَر مع GMA 24.9.0
#
#   فالنسختان على خطّ GMA نفسه تماماً. ولهذا لا ترفع هذه الإضافة
#   GMA ولا بمقدار إصدارٍ واحد.
#
#   ولماذا **ليست** 7.9.0.6.0:
#     لا وجود لها. ليست في سجلّ تغييرات Google ولا على Maven.
#     ولو كُتبت في build.gradle لفشل البناء بـ"Could not find".
#     وسلسلة 7.9.1.x الموجودة فعلاً تستهدف GMA 25.0/25.1 — أي
#     ترقيةٌ قسرية تكسر تثبيت Unity.
#
#   ونسخة Pangle SDK هنا هي 7.8.5.9 — أعلى بكثير من 4900، فمزايدة
#   إعلان فتح التطبيق (App Open Bidding) مدعومة.
#
# ⚠️ لا كود أصليّ ولا ملحق جديد
# ────────────────────────────────────────────────────────────
#   الوحدات مربوطة في لوحة AdMob بالمزايدة، فالمزاد نفسه يستدعي
#   Pangle. ولا دالة أصلية واحدة تُضاف — وهذا مقصود: كل ملحق جديد
#   يحتاج registerPlugin في MainActivity، وapply-bubble-overlay.sh
#   يُعيد كتابة ذلك الملف فيمحو أي تسجيل خارجه.
#
#   والخصوصية وتصنيف المحتوى يصلان Pangle من المزاد نفسه:
#   MobileAds.setRequestConfiguration (في setAdRequestConfig) وموافقة
#   UMP (في admob.ts) تنطبقان على كل شبكات الوساطة بلا استثناء.
#
# 🔌 مفتاح طوارئ: DISABLE_PANGLE=1 يُلغي السكربت كاملاً.
# ============================================================
set -u

if [ "${DISABLE_PANGLE:-0}" = "1" ]; then
  echo "⏭️  DISABLE_PANGLE=1 — تخطّي وسيط Pangle"
  exit 0
fi

PANGLE_VER="7.8.5.9.0"

GRADLE="android/app/build.gradle"
ROOT_GRADLE="android/build.gradle"
SETTINGS="android/settings.gradle"
RULES="android-patches/proguard-notic.pro"

[ -f "$GRADLE" ] || { echo "❌ $GRADLE غير موجود"; exit 1; }

# ── 1) التبعية ────────────────────────────────────────────────────
python3 -I - "$GRADLE" "$PANGLE_VER" <<'PYEOF'
import re, sys
path, ver = sys.argv[1], sys.argv[2]
with open(path, encoding='utf-8') as f:
    content = f.read()

if 'com.google.ads.mediation:pangle' in content:
    print('ℹ️  وسيط Pangle موجود مسبقاً — لا تغيير')
    sys.exit(0)

dep = f"""
    // ── وسيط Pangle / ByteDance (أُضيف عبر apply-pangle.sh) ────────
    // مزايدة داخل التطبيق فقط. مكتبة Pangle نفسها تصل انتقالياً مع
    // المحوّل — بخلاف Unity التي أُزيلت من حزمة محوّلها في 3.6.2.0
    // فاحتاجت سطراً صريحاً.
    //
    // المحوّل يُحمَّل بالانعكاس وقت التشغيل، فقواعد R8 في
    // proguard-notic.pro ضرورية وإلا حُذف بلا خطأ بناء.
    implementation 'com.google.ads.mediation:pangle:{ver}'
"""

if 'dependencies {' not in content:
    print('❌ لا كتلة dependencies { } في build.gradle'); sys.exit(1)

content = re.sub(r'(dependencies\s*\{)', r'\1' + dep, content, count=1)
with open(path, 'w', encoding='utf-8') as f:
    f.write(content)
print(f'✅ أُضيف محوّل Pangle {ver}')
PYEOF
[ $? -ne 0 ] && exit 1

# ── 2) التحقق ─────────────────────────────────────────────────────
echo "🔍 التحقق..."
FAIL=0

grep -q "com.google.ads.mediation:pangle:$PANGLE_VER" "$GRADLE" \
  || { echo "❌ سطر محوّل Pangle غير موجود في build.gradle"; FAIL=1; }

# المستودعان. Capacitor يُولّدهما، لكن غيابهما يُفشل البناء برسالة
# "Could not find" تُشبه خطأ النسخة تماماً — فالتمييز بينهما مُسبقاً
# يوفّر دورة بناءٍ كاملة.
REPOS_OK=0
for f in "$ROOT_GRADLE" "$SETTINGS"; do
  [ -f "$f" ] || continue
  if grep -q "google()" "$f" && grep -q "mavenCentral()" "$f"; then
    REPOS_OK=1
    echo "✅ google() و mavenCentral() في $(basename "$f")"
  fi
done
[ "$REPOS_OK" -eq 1 ] || { echo "❌ google() أو mavenCentral() مفقود من مستودعات المشروع"; FAIL=1; }

# قواعد R8 — تُفحص في ملف **المستودع** لا في النسخة المولَّدة، لأن
# المولَّدة لا توجد حتى يُشغَّل apply-r8.sh، وقد يُشغَّل بعد هذا.
if [ -f "$RULES" ]; then
  for k in "com.google.ads.mediation.pangle" "com.bytedance.sdk.openadsdk"; do
    grep -q "$k" "$RULES" || { echo "❌ قاعدة R8 لـ$k مفقودة — المحوّل سيُحذف بصمت"; FAIL=1; }
  done
  [ "$FAIL" -eq 0 ] && echo "✅ قواعد R8 لـPangle موجودة"
else
  echo "❌ $RULES مفقود من المستودع"; FAIL=1
fi

# ألّا يكون أحدٌ قد أعلن نسخة GMA أعلى يدوياً بعد apply-admob.sh.
if grep -qE "play-services-ads:2[5-9]" "$GRADLE" 2>/dev/null; then
  echo "❌ يوجد إعلان يدوي لـplay-services-ads 25+ — سيتعارض مع المحوّلين"
  FAIL=1
fi

[ "$FAIL" -ne 0 ] && { echo "   للطوارئ: DISABLE_PANGLE=1"; exit 1; }

echo "✅ وسيط Pangle $PANGLE_VER — مطبَّق ومُتحقَّق منه"
echo "   مكتبة Pangle SDK 7.8.5.9 تصل انتقالياً مع المحوّل"
echo "   خطّ GMA: 24.9.0 — نفس خطّ محوّل Unity 4.16.6.0، بلا ترقية قسرية"
