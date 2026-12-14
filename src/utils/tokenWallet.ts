/**
 * tokenWallet.ts — محفظة التوكن
 * ══════════════════════════════════════════════════════════════════════
 * ⚠️ هذا الملف **واجهةٌ للرصيد لا مالكٌ له**. الرصيد الحقيقي في
 *    Supabase، وكل قاعدة تُفرض في SQL: التتابع، ومنع تكرار المطالبة،
 *    ومنع الرصيد السالب، وسعر الطلب.
 *
 *    ما هنا نسخةٌ للعرض فقط، كي لا تنتظر الواجهة جولة شبكة لترسم رقماً.
 *    ولا تُستعمل أبداً للسماح بعملية — السماح من الخادم وحده.
 *
 * ⚠️ لا شيء هنا يرمي. فشل الشبكة يعني رصيداً غير معروف، والتطبيق
 *    يُكمل — لا ينهار ولا يمنع المستخدم بسبب انقطاعٍ مؤقّت.
 */

import { getIdentity } from './deviceIdentity';

const SUPABASE_URL = import.meta.env.VITE_SUPABASE_URL ?? '';
const ANON_KEY     = import.meta.env.VITE_SUPABASE_ANON_KEY ?? '';
const APP_TOKEN    = import.meta.env.VITE_APP_TOKEN ?? '';
const ENDPOINT     = `${SUPABASE_URL}/functions/v1/gemini-proxy`;

/** جوائز المحطات الخمس — تطابق station_reward في SQL. */
export const STATION_REWARDS = [100, 250, 450, 700, 1000] as const;

/** الهدية اليومية — 1000 توكن كل 24 ساعة. */
export const DAILY_GIFT = 1000;

export interface WalletState {
  balance: number;
  /** هل مُنحت الهدية ولو مرّة؟ يُميّز المستخدم الجديد عن العائد. */
  welcomeGranted: boolean;
  /** هل هدية اليوم متاحة الآن؟ */
  dailyGiftReady: boolean;
  /** أرقام المحطات المُطالَب بها اليوم، مرتّبة. */
  claimedToday: number[];
  /** المحطة التالية المتاحة، أو null إن اكتملت الخمس اليوم. */
  nextStation: number | null;
}

const EMPTY: WalletState = {
  balance: 0, welcomeGranted: false, dailyGiftReady: true,
  claimedToday: [], nextStation: 1,
};

let _cache: WalletState | null = null;
const listeners = new Set<(s: WalletState) => void>();

/** يشترك في تغيّرات الرصيد. يُرجع دالة إلغاء. */
export function onWalletChange(cb: (s: WalletState) => void): () => void {
  listeners.add(cb);
  if (_cache) { try { cb(_cache); } catch { /* ignore */ } }
  return () => { listeners.delete(cb); };
}

function publish(s: WalletState): WalletState {
  _cache = s;
  for (const cb of listeners) { try { cb(s); } catch { /* ignore */ } }
  return s;
}

/** آخر رصيدٍ معروف، بلا انتظار شبكة. null يعني «لم يُقرأ بعد». */
export function cachedWallet(): WalletState | null { return _cache; }

async function call(action: string, extra: Record<string, unknown> = {}): Promise<unknown> {
  if (!SUPABASE_URL) throw new Error('no supabase url');
  const { deviceId } = await getIdentity();

  const ctl = new AbortController();
  const t = setTimeout(() => ctl.abort(), 15_000);
  try {
    const res = await fetch(ENDPOINT, {
      method: 'POST',
      signal: ctl.signal,
      headers: {
        'Content-Type': 'application/json',
        apikey: ANON_KEY,
        Authorization: `Bearer ${ANON_KEY}`,
        ...(APP_TOKEN ? { 'x-app-token': APP_TOKEN } : {}),
      },
      body: JSON.stringify({ walletAction: action, deviceId, ...extra }),
    });
    if (!res.ok) throw new Error(`wallet ${res.status}`);
    return await res.json();
  } finally {
    clearTimeout(t);
  }
}

function toState(raw: unknown): WalletState {
  const d = (raw ?? {}) as Record<string, unknown>;
  return {
    balance: typeof d.balance === 'number' ? d.balance : 0,
    welcomeGranted: d.welcomeGranted === true,
    dailyGiftReady: d.dailyGiftReady === true,
    claimedToday: Array.isArray(d.claimedToday) ? (d.claimedToday as number[]) : [],
    nextStation: typeof d.nextStation === 'number' ? d.nextStation : null,
  };
}

/** يقرأ الحالة من الخادم. يُرجع آخر نسخة معروفة إن فشلت الشبكة. */
export async function refreshWallet(): Promise<WalletState> {
  try {
    return publish(toState(await call('get')));
  } catch {
    return _cache ?? EMPTY;
  }
}

/**
 * يمنح هدية اليوم (1000 توكن كل 24 ساعة).
 *
 * آمنٌ للاستدعاء في كل إقلاع ومهما تكرّر: الخادم يمنحها مرّةً واحدة
 * في اليوم التقويمي. فلا نحتاج علامةً في الجهاز — وهي علامةٌ تضيع
 * بإعادة التثبيت ويمحوها المستخدم ليأخذ الهدية مراراً.
 *
 * `first` يُميّز أول هدية في حياة الجهاز عن هدية يومٍ عادي، فتُظهر
 * الواجهة إشعار ترحيبٍ مرّةً ثم إشعاراً يومياً أهدأ.
 */
export async function grantDailyGift(): Promise<{
  granted: boolean; amount: number; balance: number; first: boolean;
}> {
  try {
    const d = (await call('daily')) as Record<string, unknown>;
    const granted = d.granted === true;
    const balance = typeof d.balance === 'number' ? d.balance : 0;
    publish({
      ...(_cache ?? EMPTY),
      balance,
      welcomeGranted: true,
      dailyGiftReady: false,
    });
    return {
      granted,
      amount: granted ? DAILY_GIFT : 0,
      balance,
      first: d.first === true,
    };
  } catch {
    return { granted: false, amount: 0, balance: _cache?.balance ?? 0, first: false };
  }
}

export type ClaimResult =
  | { ok: true; reward: number; balance: number; station: number }
  | { ok: false; error: 'out_of_order' | 'already_claimed' | 'bad_station' | 'network'; balance: number };

/**
 * يُطالب بمحطة بعد مشاهدة إعلانٍ مكتملة.
 *
 * ⚠️ تُستدعى **فقط** من معالج مكافأة الإعلان الأصلي، لا من ضغطة زرّ.
 *    والخادم يرفض الخروج عن الترتيب وتكرار المطالبة على أي حال.
 */
export async function claimStation(station: number): Promise<ClaimResult> {
  try {
    const d = (await call('claim', { station })) as Record<string, unknown>;
    if (d.ok === true) {
      const balance = typeof d.balance === 'number' ? d.balance : 0;
      // ⚠️ إزالة التكرار ضرورية لا تجميلية. بدونها، نسخةٌ متأخّرة تقول
      //    [1,2] ثم مطالبةٌ ناجحة بالمحطة 1 تُنتج ثلاثة عناصر، فتقفز
      //    "التالية" إلى 4 وتُخفي الواجهة محطتين يملكهما المستخدم.
      const claimed = [...new Set([...(_cache?.claimedToday ?? []), station])]
        .sort((a, b) => a - b);
      publish({
        ...(_cache ?? EMPTY),
        balance,
        claimedToday: claimed,
        nextStation: claimed.length >= 5 ? null : claimed.length + 1,
      });
      return { ok: true, reward: Number(d.reward) || 0, balance, station };
    }
    void refreshWallet(); // الحالة عندنا متأخّرة — نُحدّثها بلا انتظار
    return { ok: false, error: (d.error as ClaimResult['error']) ?? 'network', balance: _cache?.balance ?? 0 };
  } catch {
    return { ok: false, error: 'network', balance: _cache?.balance ?? 0 };
  }
}

export type SpendResult =
  | { ok: true; balance: number }
  | { ok: false; reason: 'insufficient' | 'network'; balance: number };

/**
 * يخصم ثمن طلبٍ واحد.
 *
 * ⚠️ المبلغ لا يُرسَل. الخادم يقرّره (10 توكن)، لأن تطبيقاً معدَّلاً
 *    سيرسل 0 لو كان المبلغ بيده.
 *
 * ⚠️ وعند فشل الشبكة نُرجع ok:true عمداً.
 *    السبب: المستخدم في نفق أو شبكته ضعيفة — ومنعُه من استعمال تطبيقه
 *    لأن خادم المحاسبة لم يُجب عقوبةٌ على عطبٍ ليس منه. والخسارة
 *    طلبٌ غير محسوب، وهي أرخص بكثير من مستخدمٍ يظنّ التطبيق معطّلاً.
 *    والخصم الحقيقي يقع في الخادم عند الطلب التالي الناجح.
 */
export async function spendForRequest(reason: string): Promise<SpendResult> {
  try {
    const d = (await call('spend', { reason })) as Record<string, unknown>;
    const balance = typeof d.balance === 'number' ? d.balance : 0;
    if (d.ok === true) {
      publish({ ...(_cache ?? EMPTY), balance });
      return { ok: true, balance };
    }
    publish({ ...(_cache ?? EMPTY), balance });
    return { ok: false, reason: 'insufficient', balance };
  } catch {
    return { ok: true, balance: _cache?.balance ?? 0 };
  }
}

/** هل الرصيد المعروف يكفي طلباً؟ للعرض فقط — السماح من الخادم. */
export function looksAffordable(): boolean {
  return (_cache?.balance ?? Infinity) >= 10;
}
