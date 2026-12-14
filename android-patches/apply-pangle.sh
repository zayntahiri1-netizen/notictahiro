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

# ── 1) مستودع Pangle ─────────────────────────────────────────────
# مكتبة Pangle (com.pangle.global:pag-sdk) **ليست** على Google Maven
# ولا على Maven Central. هي على مستودع ByteDance وحده. وبدونه يفشل
# البناء بـ"Could not find com.pangle.global:pag-sdk" — بعد أن يكون
# المحوّل نفسه قد وُجد، فتبدو الرسالة وكأن النسخة خاطئة وهي ليست كذلك.
#
# وموضع المستودعات يختلف بين قوالب Gradle، فنكتشفه ولا نفترضه:
#   • settings.gradle فيه dependencyResolutionManagement ← يُكتب فيه،
#     ويجب ألّا يُكتب في build.gradle لأن FAIL_ON_PROJECT_REPOS
#     يُفشل البناء على مستودعات المشروع.
#   • وإلا: كتلة allprojects { repositories } في build.gradle.
python3 -I - "$ROOT_GRADLE" "$SETTINGS" <<'PYEOF'
import os, re, sys
root_gradle, settings = sys.argv[1], sys.argv[2]
URL = 'https://artifact.bytedance.com/repository/pangle/'

def find_block(text, header):
    """يُعيد موضع ما بعد '{' الخاصة بالكتلة، بمطابقة أقواس حقيقية."""
    m = re.search(header + r'\s*\{', text)
    return m.end() if m else None

def inner_repos(text, start):
    """يبحث عن repositories { داخل كتلة تبدأ عند start، باحترام الأقواس."""
    depth, i = 1, start
    while i < len(text) and depth > 0:
        if text[i] == '{': depth += 1
        elif text[i] == '}': depth -= 1
        i += 1
    region = text[start:i]
    m = re.search(r'repositories\s*\{', region)
    return start + m.end() if m else None

candidates = []
for p in (settings, settings + '.kts'):
    if os.path.isfile(p):
        candidates.append((p, 'dependencyResolutionManagement'))
for p in (root_gradle, root_gradle + '.kts'):
    if os.path.isfile(p):
        candidates.append((p, 'allprojects'))

for path, header in candidates:
    text = open(path, encoding='utf-8').read()
    if 'artifact.bytedance.com' in text:
        print(f'ℹ️  مستودع Pangle موجود مسبقاً في {os.path.basename(path)}')
        sys.exit(0)
    outer = find_block(text, header)
    if outer is None:
        continue
    at = inner_repos(text, outer)
    if at is None:
        continue
    kts = path.endswith('.kts')
    # content { includeGroup } يحصر هذا المستودع في مجموعة Pangle وحدها.
    # بدونه يستشيره Gradle قبل Google في **كل** تبعية — بطءٌ في كل بناء،
    # وارتهانٌ لتوفّر خادم ByteDance حتى لحزمٍ لا علاقة لها به، وبابٌ
    # لخلط التبعيات لو نُشر فيه يوماً اسمٌ يُحاكي حزمةً رسمية.
    if kts:
        line = (f'\n        maven {{\n'
                f'            url = uri("{URL}")\n'
                f'            content {{ includeGroup("com.pangle.global") }}\n'
                f'        }}  // Pangle — apply-pangle.sh')
    else:
        line = (f'\n        maven {{\n'
                f"            url '{URL}'\n"
                f"            content {{ includeGroup 'com.pangle.global' }}\n"
                f'        }}  // Pangle — apply-pangle.sh')
    open(path, 'w', encoding='utf-8').write(text[:at] + line + text[at:])
    print(f'✅ أُضيف مستودع Pangle إلى {os.path.basename(path)} ({header})')
    sys.exit(0)

print('❌ لم أجد موضعاً صالحاً للمستودعات')
print('   لا dependencyResolutionManagement في settings.gradle')
print('   ولا allprojects { repositories } في build.gradle')
sys.exit(1)
PYEOF
[ $? -ne 0 ] && exit 1

# ── 2) التبعية ────────────────────────────────────────────────────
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

# ── 3) التحقق ─────────────────────────────────────────────────────
echo "🔍 التحقق..."
FAIL=0

grep -q "com.google.ads.mediation:pangle:$PANGLE_VER" "$GRADLE" \
  || { echo "❌ سطر محوّل Pangle غير موجود في build.gradle"; FAIL=1; }

# مستودع ByteDance. هذا هو الفحص الذي أخفقت نسخة 1.15.0: كانت تتحقق
# من google() و mavenCentral() — وهما موجودان دائماً — فمرّت بنجاحٍ
# كاذب بينما المستودع الحقيقي المطلوب غائب.
REPO_OK=0
for f in "$ROOT_GRADLE" "$ROOT_GRADLE.kts" "$SETTINGS" "$SETTINGS.kts"; do
  [ -f "$f" ] || continue
  if grep -q "artifact.bytedance.com" "$f"; then
    REPO_OK=1
    echo "✅ مستودع Pangle في $(basename "$f")"
  fi
done
[ "$REPO_OK" -eq 1 ] || {
  echo "❌ مستودع artifact.bytedance.com غائب — pag-sdk لن يُعثر عليه"
  FAIL=1
}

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
