# علامات الخصوصية في HUAWEI AppGallery — Notic Tahiro

النسخة: **1.12.0** · مبنيّ على فحص `src/` و`android-patches/` في 2 ديسمبر 2026

---

## أولاً: ما يجب أن تعرفه قبل أن تملأ أي حقل

أجهزة Huawei من Mate 30 (2019) وما بعدها **لا تحتوي خدمات Google
المحمولة (GMS)**. وفي تطبيقك أربع تبعيات تعتمد عليها:

| التبعية | على جهاز Huawei بلا GMS |
|---|---|
| AdMob (إعلانات Google) | **لا تعمل** — لا إعلانات ولا دخل ولا معرّف إعلاني |
| Firebase Analytics | **لا تجمع شيئاً** |
| Play Age Signals | غير متاحة — والكود يتراجع إلى `unknown` بسلام (مُصمَّم لذلك) |
| محرّك النطق من Google | غائب — يعتمد النطق على محرّك Huawei، وقد لا يدعم العربية |
| **Unity Ads** (1.13.0) | **تعمل بلا GMS** — لكنها الآن داخل مزاد AdMob فقط، والمزاد يحتاج GMS. فلا إعلانات على HMS حتى يُنفَّذ المسار المباشر |

وما **يعمل** بلا GMS: الملاحظات، والذكاء الاصطناعي (HTTPS عادي إلى
Supabase)، وتفريغ الصوت، والديون، والميزانية، والعادات، والوقت،
والرسم المعرفي، والفقاعة العائمة، والقفل المشفَّر، والنسخ، والمزامنة.
أي أن التطبيق يعمل كاملاً تقريباً — بلا إعلانات وبلا تحليلات.

**ومع ذلك: صرِّح بالإعلانات والتحليلات.** السبب أن الحزمة تحتوي
المكتبتين، وهما تجمعان فعلاً على الأجهزة التي فيها GMS (أجهزة Huawei
القديمة، وأجهزة Honor). والتصريح بما لا يُجمَع أحياناً ليس مخالفة،
وعدم التصريح بما يُجمَع أحياناً مخالفة.

---

## ثانياً: الطريق إلى الشاشة

1. افتح `developer.huawei.com` وسجّل الدخول، ثم **AppGallery Connect**.
2. من الأعلى اختر **My apps** (التطبيقات والخدمات الذرية).
3. اضغط اسم تطبيقك **Notic Tahiro**.
4. من القائمة الجانبية: **Distribute** ← **Version information**
   (معلومات الإصدار).
5. انزل في الصفحة إلى منطقة **Privacy tags** (علامات الخصوصية).
6. عند **Collect personal data** اختر **Yes**.

اختيار **Yes** مُلزم: تطبيقك يُرسل نصّ ملاحظاتك والتسجيلات الصوتية إلى
خادم خارج الجهاز. فاختيار **No** إقرارٌ كاذب.

---

## ثالثاً: سيناريوهات الخدمة — ماذا تختار

ستجد سبعة. اختر هذه الأربعة:

| السيناريو | اختَره؟ | السبب |
|---|---|---|
| **App functionality** | ✅ نعم | الذكاء الاصطناعي، تفريغ الصوت، المزامنة، الحافظة |
| **Analytics** | ✅ نعم | Firebase Analytics في الحزمة بطبقتين |
| **Advertising and marketing** | ✅ نعم | AdMob في الحزمة |
| **Disclosure to third parties** | ✅ نعم | بيانات الإعلانات والتحليلات تذهب إلى Google |
| **Product personalization** | ✅ نعم | الاقتراحات الاستباقية وإحاطة الصباح وقوالب مُخصَّصة |
| **Cross-border transfer** | ⚠️ قرارك | انظر القسم السادس |
| **Others** | ❌ لا | لا غرض خارج ما سبق |

---

## رابعاً: عناصر البيانات في كل سيناريو

الأسماء الإنجليزية هي ما تراه في الواجهة حرفياً — اضغطها كما هي.

### 1) App functionality

| الفئة (Category) | العنصر (Data item) | ماذا يفعل تطبيقك |
|---|---|---|
| User information | **Text information** | نصّ الملاحظة والسؤال يُرسَل إلى Gemini عبر خادمك |
| User information | **Audio recording** | المقطع الصوتي يُرسَل لتفريغه نصّاً (`audioBase64`) |
| User information | **Pasteboard** | يُقرأ محتوى الحافظة لاقتراح لصقه — **على الجهاز وحده** |
| User information | **Image or video** | المرفقات تُحفَظ على الجهاز، ولا تُرسَل |
| Financial information | **Other financial information** | الديون والميزانية قد تُدرَج في نصّ طلب الذكاء الاصطناعي |
| Basic information | **Phone number** | رقم المدين يكتبه المستخدم ويُحفَظ محلياً لرابط واتساب |
| Identifiers | **User identifiers** | معرّف UUID يُنشئه التطبيق للمزامنة بين جهازَيك |
| Device information | **IP address** | يُجزَّأ (hash) في الخادم لضبط الحصص ومنع الإساءة |
| App information | **App settings** | اللغة والمظهر والتفضيلات — محلياً |

### 2) Analytics

| الفئة | العنصر |
|---|---|
| App information | **App run logs** (سجلّات الأعطال) |
| App information | **App usage information** (التفاعلات) |
| Identifiers | **User identifiers** (معرّف نسخة التحليلات) |
| Device information | **Other hardware and software parameters/System settings** |
| Device information | **Network type** |
| Device information | **IP address** |

### 3) Advertising and marketing

**تغيّر في 1.13.0:** أُضيف وسيط Unity Ads
(`com.unity3d.ads:unity-ads:4.16.6`). وUnity طرفٌ ثالث مستقلّ يجمع
معرّفاته وبيانات جهازه بنفسه — فالإقرار توسّع.

| الفئة | العنصر | الجامع |
|---|---|---|
| Identifiers | **User identifiers** | Google (AAID) و**Unity** (معرّف التثبيت) |
| Device information | **IP address** | Google و**Unity** |
| App information | **App usage information** | Google و**Unity** |
| Device information | **Other hardware and software parameters/System settings** | **Unity** (الطراز والنظام لاستهداف الإعلان) |
| Device information | **Network type** | **Unity** |

⚠️ **لا تختر OAID ولا ODID بعد.** هذان معرّفا Huawei الإعلانيان.
المسار الحالي يعمل عبر مزاد AdMob، وهو لا يعمل إلا مع خدمات Google —
أي لا يصل أجهزة HMS أصلاً، فلا OAID يُجمَع. وحين يُنفَّذ مسار Unity
المباشر لأجهزة HMS (انظر القسم التاسع) أضِف **OAID** حينها، فUnity
تستعمله على أجهزة Huawei.

### 4) Disclosure to third parties

| الفئة | العنصر | الجهة |
|---|---|---|
| Identifiers | **User identifiers** | Google (AdMob + Analytics) و**Unity Ads** |
| App information | **App usage information** | Google (Analytics) و**Unity Ads** |
| App information | **App run logs** | Google (Analytics) |
| Device information | **IP address** | Google و**Unity Ads** |
| Device information | **Other hardware and software parameters/System settings** | **Unity Ads** |

**Unity Technologies جهةٌ مُشغِّلة مستقلّة** لا مزوّد خدمة يعمل بأمرك:
تستقبل البيانات وتستعملها لحسابها في شبكتها الإعلانية. فهي تُدرَج هنا،
بخلاف Gemini الذي يُعالج بأمرك لغرضٍ واحد (انظر القسم السابع).

### 5) Product personalization

| الفئة | العنصر |
|---|---|
| User information | **Text information** |
| App information | **App usage information** |

---

## خامساً: ما لا تختاره — ولماذا

تطبيقك نظيف هنا، والتصريح الزائد يُخيف المستخدم بلا سبب:

| الفئة | لا تختر شيئاً منها لأن |
|---|---|
| Contact information | لا `READ_CONTACTS`. المشاركة برابط `wa.me` يضغطه المستخدم |
| Location information | لا إذن موقع من أي نوع |
| Fitness and health information | لا شيء صحّي |
| Special category data | لا بصمة ولا بصمة صوت ولا تعرّف وجه |
| Transaction information | لا مدفوعات ولا Play Billing |
| Financial information → Bank account information | لا ربط بأي حساب بنكي |

وأذونات تطبيقك أحد عشر فقط: الإنترنت، وحالة الشبكة، وحالة الواي‑فاي،
والميكروفون، وإعدادات الصوت، والإشعارات، والإقلاع، والمنبّه الدقيق،
والنافذة العائمة، وخدمتان أماميتان. لا موقع، ولا جهات اتصال، ولا رسائل،
ولا وصول عامّ للتخزين.

---

## سادساً: النقل عبر الحدود — قرارٌ لك لا لي

تعريف Huawei: **«إرسال البيانات إلى جهات مُشغِّلة خارج الصين
القارّية»**. وخادمك (Supabase) وGemini كلاهما خارجها.

- **إن استبعدتَ الصين القارّية من التوزيع** → لا تختر هذا السيناريو،
  ولا تنطبق عليك التزامات PIPL.
- **إن أدرجتَ الصين القارّية** → يجب أن تختاره، وتُدرِج فيه **كل** عنصر
  في «App functionality» أعلاه. وقانون PIPL يُضيف حينها التزامات أثقل:
  موافقة منفصلة صريحة على النقل عبر الحدود، وقد يلزم تقييم أمني.

**توصيتي العملية:** استبعد الصين القارّية. أنت مطوّر منفرد، والتزامات
PIPL للنقل عبر الحدود عبءٌ ثقيل مقابل سوقٍ لن تخدمه بالعربية أصلاً.
ويبقى لك سوق AppGallery العالمي كاملاً.

ولستُ محامياً، والقرار قرارك.

---

## سابعاً: لماذا قائمة Huawei أطول من قائمة Google

هذا سؤال سيُحيّرك إن قارنتَ، فالجواب مهم:

**Google تعني بـ«الجمع» الخروج من الجهاز.** فالحافظة والمرفقات وأرقام
الهاتف لا تُصرَّح عندها، لأنها لا تُغادر الجهاز.

**Huawei تعني بـ«الجمع» الوصول إلى البيانات الشخصية**، خروجاً أو لا.
ولذلك صرّحنا هنا بالحافظة والمرفقات والأرقام.

والحافظة بالذات تُراجَع في الصين مراجعةً مشدّدة، بعد سلسلة فضائح
لتطبيقات كانت تقرؤها بصمت. وتطبيقك يقرؤها — ويُحلّلها محلياً بلا إرسال
(صفر استدعاء خادم في `SmartClipboard.tsx`) — لكن عدم التصريح بها سببُ
رفض معروف عند Huawei.

---

## ثامناً: بعد الحفظ

1. اضغط **Save**، ثم افتح تبويب **Summary** وراجع القائمة كاملة.
2. سياسة الخصوصية مطلوبة أيضاً في **App information**. ضع:
   `https://notictahiro.web.app/privacy`
3. رابط حذف البيانات: `https://notictahiro.web.app/delete-data`
4. تصنيف المحتوى عند Huawei مستقلّ عن IARC — تملؤه في **App
   information** على حدة.

## تاسعاً: المسار المباشر لأجهزة HMS — غير مُنفَّذ بعد

وسيط Unity في 1.13.0 يرفع نسبة التعبئة وسعر الألف لـ**كل** مستخدمي
GMS فوراً. لكنه لا يصل أجهزة Huawei الحديثة، لأن المزاد نفسه يحتاج
خدمات Google.

وتشغيل Unity مباشرةً على تلك الأجهزة (Game ID `800486624`، والموضعان
`BP_Banner_Android` و`BP_Interstitial_Android`) يحتاج كود واجهة أصلياً:
`BannerView` يُضاف إلى شجرة عرض النشاط، أسفل الشاشة، يحترم المساحات
الآمنة ولا يغطّي زرّاً ولا حقل إدخال. وذلك ما لا يُصرَّف ولا يُرى من
بيئة لا أندرويد فيها — والمُحكِّم الوحيد فيه جهاز Huawei حقيقي.

فأُجِّل إلى سكربت مستقلّ بعد أن يُثبت هذا البناء نجاحه. ولا عائد مفقود
في التأجيل: لا مستخدم HMS لك قبل نشر التطبيق في AppGallery أصلاً.

وحين يُنفَّذ، أضِف إلى Advertising وDisclosure: **OAID**.

## ما يجب تحديثه حين يتغيّر التطبيق

- نُفّذ مسار Unity المباشر → أضِف **OAID** تحت Advertising وDisclosure.
- أضفتَ إعلانات Huawei (Petal Ads) → أضِف **OAID** تحت Advertising.
- أضفتَ تسجيل دخول أو مزامنة بحساب → أضِف **Account information** تحت
  App functionality، و**Name** و**Email address** إن جُمعا.
- أضفتَ موقعاً جغرافياً → أضِف الفئة كاملة، وهي من أكثر ما يُراجَع.
- أزلتَ AdMob أو Analytics → أزِل سيناريوهَيهما بدل تركهما.
