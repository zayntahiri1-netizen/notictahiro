/**
 * unityAds.ts — جسر Unity Ads المباشر، لأجهزة بلا خدمات Google Play
 * ──────────────────────────────────────────────────────────────────────
 * لماذا مسارٌ ثانٍ للإعلانات:
 *   مزاد AdMob — ومعه وسيط Unity — يحتاج خدمات Google Play. وأجهزة
 *   Huawei من Mate 30 (2019) وما بعدها بلا GMS، فلا يصلها إعلانٌ واحد
 *   عبر المزاد. هذا المسار يُشغّل Unity مباشرةً عليها.
 *
 * ⚠️ هذا الملف **جسرٌ بلا حالة**. كل حالة البانر (معروض، مخفيّ،
 *    ارتفاعه، مشتركو الارتفاع) تبقى في admob.ts وحده — فهي آلة حالةٍ
 *    مُجرَّبة أُصلحت فيها عللٌ بعينها (حارس التوازي، فرق hide/remove،
 *    الارتفاع المحجوز قبل أول حدث). وجودُ حالةٍ ثانية بجوارها يُنتج
 *    خلافاً بينهما لا يظهر إلا على جهاز مستخدم.
 *
 * ⚠️ الارتفاع 50 بوحدة dp، و1 dp = 1 CSS px في WebView — فالقيمة
 *    تُبَثّ في --banner-h كما يبثّها مسار AdMob، ويحجز لها كل تخطيط
 *    مساحته بالطريق نفسه. ولهذا لا يتغيّر AdBanner.tsx ولا أي صفحة.
 *
 * ⚠️ لا شيء هنا يرمي خطأً. غياب الدالة الأصلية (السكربت مُعطَّل) أو أي
 *    فشل يعود جواباً سلبياً، فيُكمل التطبيق بلا إعلانات لا بانهيار.
 */

import { Capacitor, registerPlugin } from '@capacitor/core';
import type { PluginListenerHandle } from '@capacitor/core';

/** معرّف اللعبة ومواضع الإعلانات — من لوحة Unity Ads. */
export const UNITY_GAME_ID = '800486624';
export const UNITY_PLACEMENTS = {
  banner: 'BP_Banner_Android',
  interstitial: 'BP_Interstitial_Android',
} as const;

/**
 * ارتفاع بانر Unity القياسي (320×50 dp).
 * يطابق UNITY_BANNER_DP في الطبقة الأصلية — لا تُغيّر أحدهما وحده.
 */
export const UNITY_BANNER_HEIGHT = 50;

interface UnityBridge {
  unityInit(o: { gameId: string; testMode: boolean }): Promise<{
    ready: boolean; privacyApplied?: boolean; error: string | null;
  }>;
  unityShowBanner(o: { placementId: string }): Promise<{
    shown: boolean; height: number; error: string | null;
  }>;
  unityHideBanner(): Promise<void>;
  unityResumeBanner(): Promise<{ shown: boolean }>;
  unityRemoveBanner(): Promise<void>;
  unityShowInterstitial(o: { placementId: string }): Promise<{
    shown: boolean; error: string | null;
  }>;
  addListener(
    event: 'unityBannerHeight',
    cb: (d: { height: number }) => void,
  ): Promise<PluginListenerHandle>;
}

// الملحق نفسه الذي يُسجّله bubbleOverlay.ts — الدوال تعيش داخله، لأن كل
// ملحق مستقلّ يحتاج registerPlugin في MainActivity الذي يمحوه سكربت
// الفقاعة. نفس السابقة التي اتّبعها apply-share-target.sh.
const Bridge = registerPlugin<UnityBridge>('BubbleOverlay');

let _ready = false;
let _initPromise: Promise<boolean> | null = null;
let _lastError: string | null = null;
let _privacyApplied = false;

function supported(): boolean {
  try {
    return Capacitor.isNativePlatform() && Capacitor.getPlatform() === 'android';
  } catch { return false; }
}

/**
 * يُهيّئ Unity مرة واحدة. آمنٌ للاستدعاء مراراً ومتوازياً.
 *
 * وضع الاختبار يتبع وضع اختبار AdMob نفسه (IS_TESTING في admob.ts)،
 * ويُمرَّر من هناك — فلا علمَين للاختبار يفترقان.
 */
export function initUnity(testMode: boolean): Promise<boolean> {
  if (_ready) return Promise.resolve(true);
  if (_initPromise) return _initPromise;
  if (!supported()) return Promise.resolve(false);

  _initPromise = (async () => {
    try {
      const r = await Bridge.unityInit({ gameId: UNITY_GAME_ID, testMode });
      _ready = r.ready === true;
      _privacyApplied = r.privacyApplied === true;
      _lastError = r.error ?? null;
      if (!_ready) _initPromise = null; // نسمح بمحاولة لاحقة
      return _ready;
    } catch (e) {
      _lastError = String(e);
      _initPromise = null;
      return false;
    }
  })();
  return _initPromise;
}

export function isUnityReady(): boolean { return _ready; }

export function getUnityDiagnostics() {
  return {
    ready: _ready,
    gameId: UNITY_GAME_ID,
    bannerPlacement: UNITY_PLACEMENTS.banner,
    interstitialPlacement: UNITY_PLACEMENTS.interstitial,
    /**
     * هل ضُبطت إشارة الخصوصية المتحفّظة؟ false يعني أن الطبقة الأصلية
     * لم تجد setUserConsent ولا MetaData — وهو ما يستحق النظر، لأن
     * المسار المباشر بلا UMP يعتمد عليها وحدها.
     */
    privacyApplied: _privacyApplied,
    lastError: _lastError,
  };
}

/** يعرض البانر. يُرجع الارتفاع الفعلي، أو 0 إن لم يُعرَض. */
export async function showUnityBanner(): Promise<number> {
  if (!supported() || !_ready) return 0;
  try {
    const r = await Bridge.unityShowBanner({ placementId: UNITY_PLACEMENTS.banner });
    if (r.error) _lastError = r.error;
    return r.shown ? (r.height || UNITY_BANNER_HEIGHT) : 0;
  } catch (e) {
    _lastError = String(e);
    return 0;
  }
}

export async function hideUnityBanner(): Promise<void> {
  if (!supported()) return;
  try { await Bridge.unityHideBanner(); } catch { /* غير حرج */ }
}

/** يُعيد إظهار بانر مُخفى بلا طلب إعلان جديد. يُرجع الارتفاع أو 0. */
export async function resumeUnityBanner(): Promise<number> {
  if (!supported() || !_ready) return 0;
  try {
    const r = await Bridge.unityResumeBanner();
    return r.shown ? UNITY_BANNER_HEIGHT : 0;
  } catch { return 0; }
}

export async function removeUnityBanner(): Promise<void> {
  if (!supported()) return;
  try { await Bridge.unityRemoveBanner(); } catch { /* غير حرج */ }
}

/** يُحمّل إعلاناً بينياً ويعرضه. يُرجع true إن بدأ العرض فعلاً. */
export async function showUnityInterstitial(): Promise<boolean> {
  if (!supported() || !_ready) return false;
  try {
    const r = await Bridge.unityShowInterstitial({
      placementId: UNITY_PLACEMENTS.interstitial,
    });
    if (r.error) _lastError = r.error;
    return r.shown === true;
  } catch (e) {
    _lastError = String(e);
    return false;
  }
}

/**
 * يشترك في أحداث ارتفاع بانر Unity.
 *
 * الطبقة الأصلية تبثّ 0 عند فشل التحميل أو الإزالة — وهذا مقصود: مساحةٌ
 * محجوزة لإعلانٍ لم يأتِ تُفسد التخطيط وتُظهر فراغاً، وقد تُبعد أزراراً
 * عن مواضعها بلا سبب.
 */
export async function onUnityBannerHeight(
  cb: (h: number) => void,
): Promise<() => void> {
  if (!supported()) return () => {};
  try {
    const handle = await Bridge.addListener('unityBannerHeight', (d) => {
      try { cb(typeof d?.height === 'number' ? d.height : 0); } catch { /* ignore */ }
    });
    return () => { try { void handle.remove(); } catch { /* ignore */ } };
  } catch {
    return () => {};
  }
}
