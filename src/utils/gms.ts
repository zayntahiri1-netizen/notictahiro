/**
 * gms.ts — هل خدمات Google Play متوفّرة على هذا الجهاز؟
 * ──────────────────────────────────────────────────────────────────────
 * لماذا هذا الملف موجود:
 *   أجهزة Huawei من Mate 30 (2019) وما بعدها تُشحَن بلا خدمات Google
 *   المحمولة. وعلى تلك الأجهزة تفشل تهيئة AdMob — لكنها تفشل **بعد
 *   انتظار**: ثماني ثوانٍ لمهلة نموذج الموافقة، ثم محاولات تهيئة بمهلة
 *   عشر ثوانٍ لكلٍّ منها. أي نحو ثماني عشرة ثانية في كل إقلاع، تُنتج
 *   صفر إعلان.
 *
 *   فمعرفةُ ذلك في مللي ثانية واحدة توفّر هذا كلَّه. وهي أيضاً الشرط
 *   الذي يُبنى عليه مسارُ إعلاناتٍ بديل لتلك الأجهزة.
 *
 * ⚠️ الدالة الأصلية في BubbleOverlayPlugin.java، أُضيفت عبر
 *    android-patches/apply-unity-mediation.sh. ولا ملحق مستقلّ لها
 *    لأن MainActivity يُعيد كتابته سكربت الفقاعة فيمحو أي registerPlugin.
 *
 * ⚠️ لا شيء هنا يرمي خطأً. الغياب والخطأ كلاهما يعود «غير متوفّرة»،
 *    وهو الجواب الصحيح في الحالتين.
 */

import { Capacitor, registerPlugin } from '@capacitor/core';

interface GmsBridge {
  checkGms(): Promise<{ available: boolean; status: number; error: string | null }>;
}

// الملحق نفسه الذي يُسجّله bubbleOverlay.ts — الدالة تعيش داخله.
const Bridge = registerPlugin<GmsBridge>('BubbleOverlay');

export interface GmsStatus {
  available: boolean;
  /** رمز ConnectionResult من أندرويد. 0 = SUCCESS. −1 = لم يُقرأ. */
  status: number;
  error: string | null;
  /** هل سُئل النظام فعلاً، أم كان الجواب استنتاجاً؟ */
  checked: boolean;
}

const UNKNOWN: GmsStatus = { available: false, status: -1, error: null, checked: false };

let _cached: GmsStatus | null = null;

/**
 * يفحص توفّر GMS مرة واحدة ويُخزّن النتيجة.
 *
 * التخزين مقصود: الجواب لا يتغيّر أثناء عمل التطبيق — فخدمات Google
 * لا تُثبَّت ولا تُحذف وهو يعمل. وفحصٌ واحد يكفي لكل الجلسة.
 *
 * على الويب وiOS نُرجع «غير متوفّرة» مع checked=false: فالسؤال لا معنى
 * له هناك، والتمييز مهم كي لا يُقرأ كأن جهازاً أندرويد رفض الفحص.
 */
export async function getGmsStatus(): Promise<GmsStatus> {
  if (_cached) return _cached;

  let platformAndroid = false;
  try {
    platformAndroid = Capacitor.isNativePlatform() && Capacitor.getPlatform() === 'android';
  } catch { /* نُعامله كغير أندرويد */ }

  if (!platformAndroid) {
    _cached = { ...UNKNOWN };
    return _cached;
  }

  try {
    const r = await Bridge.checkGms();
    _cached = {
      available: r.available === true,
      status: typeof r.status === 'number' ? r.status : -1,
      error: r.error || null,
      checked: true,
    };
  } catch (e) {
    // الدالة غير موجودة (السكربت مُعطَّل) أو الجسر فشل.
    // لا نفترض التوفّر: الافتراض الخطأ يُعيدنا إلى الانتظار الطويل.
    _cached = { available: false, status: -1, error: String(e), checked: false };
  }
  return _cached;
}

/** اختصار. استعمل getGmsStatus إن احتجت السبب أو رمز الحالة. */
export async function isGmsAvailable(): Promise<boolean> {
  return (await getGmsStatus()).available;
}

/** للاختبار: يُنسي النتيجة المخزّنة فيُعاد الفحص. */
export function resetGmsCache(): void {
  _cached = null;
}
