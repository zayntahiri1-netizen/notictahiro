/**
 * ageSignals.ts — جسر JS↔Native لواجهة Play Age Signals (الإصدار 0.0.6)
 * ─────────────────────────────────────────────────────────────────────
 * لماذا هذا الملف موجود:
 *   قانون كاليفورنيا AB 1043 ولائحة البرازيل Digital ECA يسريان في
 *   1 يناير 2027، وGoogle تُرجع نطاق عمر المستخدم في المنطقتين «على
 *   أساس إلزامي» من ذلك التاريخ. وAB 1043 — بحسب التحليل القانوني —
 *   يُلزم المطوّر بطلب الإشارة عند التنزيل والتشغيل، وينطبق على كل
 *   التطبيقات لا على ما يستهدف الأطفال وحده.
 *
 *   والجمهور المستهدف المعلَن لهذا التطبيق في Play Console هو
 *   13–15 و16–17 و18+. أي أن المراهقين جمهورٌ مقصود، لا عابر.
 *
 * ⚠️ الملحق الأصلي: لا يوجد ملحق مستقل. الدالتان مُضافتان إلى
 *    BubbleOverlayPlugin.java عبر android-patches/apply-age-signals.sh.
 *    وسبب ذلك سابقةٌ في هذا المشروع نفسه: كل ملحق جديد يحتاج
 *    registerPlugin في MainActivity، وMainActivity يُعيد كتابته
 *    apply-bubble-overlay.sh فيمحو أي تسجيل أُضيف في مكان آخر. وقد
 *    اصطدم apply-share-target.sh بهذا من قبل فاختار الحلّ نفسه.
 *
 * ⚠️ لا شيء هنا يرمي خطأً. على الويب وiOS، وعلى أندرويد بلا متجر Play
 *    حديث، وعند أي فشل في الشبكة أو الخدمة — تُعاد لقطةٌ بحالة
 *    'unknown'. وسلوك التطبيق حينها هو سلوكه قبل هذه الميزة حرفياً.
 *    فلا يجوز أن تُعطّل ميزةُ امتثالٍ تطبيقاً يعمل.
 */

import { Capacitor, registerPlugin } from '@capacitor/core';

/** نطاق العمر كما تُرجعه Play. النطاقات الافتراضية: 0–12، 13–15، 16–17، 18+. */
export type AgeBand = 'unknown' | 'under13' | '13-15' | '16-17' | '18plus';

/** حالة مشاركة العمر من requestAgeSignalsAccess. */
export type SharingStatus = 'shared' | 'not_shared' | 'verification_required' | 'unknown';

export interface AgeSignalsSnapshot {
  /** هل استطاع الجهاز الوصول إلى الواجهة أصلاً؟ */
  available: boolean;
  /** هل تنطبق مشاركة العمر الإلزامية على هذا المستخدم؟ (البرازيل، كاليفورنيا) */
  mandatorySharing: boolean;
  status: SharingStatus;
  /** الحدّ الأدنى الشامل، أو null إن لم يُشارك العمر. */
  ageLower: number | null;
  /** الحدّ الأعلى الشامل، أو null لنطاق مفتوح مثل [18، ∞). */
  ageUpper: number | null;
  band: AgeBand;
  /** معرّف التثبيت من Play — للتشخيص فقط، ولا يُخزَّن ولا يُرسَل. */
  installId: string | null;
  error: string | null;
}

const UNKNOWN: AgeSignalsSnapshot = {
  available: false,
  mandatorySharing: false,
  status: 'unknown',
  ageLower: null,
  ageUpper: null,
  band: 'unknown',
  installId: null,
  error: null,
};

interface AgeSignalsBridge {
  checkAgeSignals(): Promise<{
    available: boolean;
    mandatorySharing: boolean;
    status: string;
    ageLower: number | null;
    ageUpper: number | null;
    installId: string | null;
    error: string | null;
  }>;
  setAdRequestConfig(options: {
    underAgeOfConsent: boolean;
    maxAdContentRating: string;
  }): Promise<void>;
}

// نُسجّل الملحق نفسه الذي يُسجّله bubbleOverlay.ts — فالدالتان تعيشان
// داخله. وفصل الملفّين مقصود: المنطق هنا لا شأن له بالفقاعة.
const Bridge = registerPlugin<AgeSignalsBridge>('BubbleOverlay');

/**
 * سقف تصنيف محتوى الإعلانات.
 *
 * ⚠️ يجب أن يُطابق ما ضبطتَه في لوحة AdMob (عناصر التحكّم في الحجب ←
 *    تقييم محتوى الإعلان)، ويجب ألّا يتجاوز تصنيف التطبيق في Play.
 *    وتصنيف هذا التطبيق «جميع الأعمار / 3+»، فالمطابق له G.
 *
 *    ونصّ Google: «يجب أن تكون الإعلانات وعروضها المرتبطة ملائمة
 *    لتصنيف محتوى تطبيقك»، وعقوبة التعارض الإزالة أو التعليق.
 *
 *    إن رفعتَ التصنيف في Play لاحقاً عبر استبيان IARC، بدّل هذا السطر
 *    وحده — لا مكان آخر يحمل هذه القيمة.
 */
export const AD_CONTENT_RATING: 'G' | 'PG' | 'T' | 'MA' = 'G';

/** الواجهة أندرويد فقط. */
export function isAgeSignalsSupported(): boolean {
  try {
    return Capacitor.isNativePlatform() && Capacitor.getPlatform() === 'android';
  } catch {
    return false;
  }
}

/** يُحوّل الحدّين الرقميّين إلى نطاق مُسمّى، بلا افتراض النطاقات الافتراضية. */
function toBand(lower: number | null, upper: number | null): AgeBand {
  if (lower === null || lower === undefined) return 'unknown';
  if (upper !== null && upper !== undefined && upper <= 12) return 'under13';
  if (lower >= 18) return '18plus';
  if (lower >= 16) return '16-17';
  if (lower >= 13) return '13-15';
  return 'under13';
}

function toStatus(raw: string | null | undefined): SharingStatus {
  switch ((raw || '').toLowerCase()) {
    case 'shared': return 'shared';
    case 'not_shared': return 'not_shared';
    case 'verification_required': return 'verification_required';
    default: return 'unknown';
  }
}

/**
 * يقرأ إشارات العمر. لا يرمي خطأً أبداً.
 *
 * الخطوات الثلاث تجري في الطبقة الأصلية: getApplicableAgeFeatures ثم
 * requestAgeSignalsAccess ثم checkAgeSignals. وإن توقّفت عند أي خطوة
 * عادت اللقطة بما وصل إليه، لا بخطأ.
 */
export async function readAgeSignals(): Promise<AgeSignalsSnapshot> {
  if (!isAgeSignalsSupported()) return UNKNOWN;
  try {
    const r = await Bridge.checkAgeSignals();
    const lower = typeof r.ageLower === 'number' ? r.ageLower : null;
    const upper = typeof r.ageUpper === 'number' ? r.ageUpper : null;
    return {
      available: r.available === true,
      mandatorySharing: r.mandatorySharing === true,
      status: toStatus(r.status),
      ageLower: lower,
      ageUpper: upper,
      band: toBand(lower, upper),
      installId: r.installId || null,
      error: r.error || null,
    };
  } catch (e) {
    // الدالة غير موجودة (السكربت مُعطَّل)، أو المكتبة غائبة، أو خطأ خدمة.
    return { ...UNKNOWN, error: String(e) };
  }
}

/**
 * هل يُعامَل المستخدم كمَن هو تحت سنّ الموافقة؟
 *
 * سنّ الموافقة في معظم دول الاتحاد الأوروبي **16**. وصفحة Google عن
 * الجمهور المستهدف تقول عن 13–15 و16–17 إنها «قد تُعتبر مُشتمِلةً على
 * أطفال في بعض النطاقات المحلية»، وتُلزم المطوّر بتقدير ذلك.
 *
 * القاعدة: صحيحٌ **فقط إذا عَلِمنا** أن المستخدم تحت 16 — أي أن الحدّ
 * الأعلى معروفٌ وأقلّ من 16. فالنطاق المفتوح [13، ∞) يعني «13 أو أكبر»
 * ولا يُستنتج منه شيء، و[16، 17] فوق سنّ الموافقة لا تحته.
 *
 * وعند 'unknown' تبقى القيمة false. وهذا مقصود: العلم هو ما يُفعّل هذا
 * العلم، وتفعيله على كل مجهولٍ يُلغي الإعلانات المخصّصة لجميع من لم
 * يُشارك عمره — وهم الأكثرية — وليس هذا ما تقصده Google به.
 */
export function deriveUnderAgeOfConsent(s: AgeSignalsSnapshot): boolean {
  return s.ageUpper !== null && s.ageUpper < 16;
}

/**
 * يُطبّق الإعدادين على MobileAds أصلياً عبر setRequestConfiguration.
 *
 * ولمَ أصلياً لا عبر خيارات AdMob.initialize: لم أتمكّن من إثبات أن
 * الإضافة المثبَّتة تُتيح هذين العلمين في JavaScript. والطبقة الأصلية
 * تُتيحهما يقيناً، ولا تعتمد على إصدار الإضافة ولا على تغيّر واجهتها.
 *
 * يجب أن يُستدعى **قبل** تحميل أي إعلان.
 */
export async function applyAdAgeConfig(s: AgeSignalsSnapshot): Promise<boolean> {
  if (!isAgeSignalsSupported()) return false;
  try {
    await Bridge.setAdRequestConfig({
      underAgeOfConsent: deriveUnderAgeOfConsent(s),
      maxAdContentRating: AD_CONTENT_RATING,
    });
    return true;
  } catch {
    return false; // غير حرج: الإعلانات تعمل، والسقف مضبوط في لوحة AdMob أيضاً
  }
}
