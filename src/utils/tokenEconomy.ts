/**
 * tokenEconomy.ts — تقليص استهلاك التوكن قبل مغادرة الجهاز
 * ══════════════════════════════════════════════════════════════════════
 * المبدأ: أرخص توكن هو الذي لا يُرسَل. فكل ما يمكن تقليصه هنا — في
 * المتصفّح، بلا تكلفة — يُقلَّص قبل أن يصير فاتورةً على أي مزوّد.
 *
 * ولا شيء هنا يرمي خطأً: دوالّ التنظيف تُرجع النصّ كما هو عند أي شكٍّ،
 * لأن إفساد مُدخَل المستخدم أسوأ بكثير من إرسال توكن زائد.
 */

// ═══════════════════════════════════════════════════════════════════════
//  1) التشكيل
// ═══════════════════════════════════════════════════════════════════════
/**
 * حركات التشكيل العربية تُضاعف عدد التوكن تقريباً: كل حركة محرفٌ
 * مستقلّ في ترميز النموذج، فكلمة «مُحَمَّد» تكلّف ضعف «محمد» بلا أي
 * فرقٍ في الفهم.
 *
 * ⚠️ النطاق محسوب لا شامل. نحذف:
 *   U+064B–U+0652  الحركات نفسها (تنوين، فتحة، ضمة، كسرة، شدة، سكون)
 *   U+0670         الألف الخنجرية (شائعة في النصّ القرآني)
 *   U+0640         التطويل (الكشيدة) — زينةٌ بلا معنى تكلّف توكناً
 *
 * ولا نحذف U+0653–U+0655 (المدّة والهمزة العلوية والسفلية) لأنها قد
 * تكون جزءاً من بنية الحرف لا زينةً عليه، وحذفها يغيّر الكلمة.
 */
const DIACRITICS = /[ً-ْٰـ]/g;

export function stripDiacritics(text: string): string {
  if (!text) return text;
  try {
    return text.replace(DIACRITICS, '');
  } catch {
    return text;
  }
}

/** نسبة التشكيل في النصّ — لقياس الفائدة قبل الحذف. */
export function diacriticRatio(text: string): number {
  if (!text) return 0;
  const marks = text.match(DIACRITICS)?.length ?? 0;
  return marks / text.length;
}

// ═══════════════════════════════════════════════════════════════════════
//  2) تنظيف المُدخَل
// ═══════════════════════════════════════════════════════════════════════
/** أقصى طول للطلب الواحد. ما بعده يُقصّ ويُنبَّه المستخدم. */
export const MAX_INPUT_CHARS = 8000;

export interface CleanResult {
  text: string;
  truncated: boolean;
  removedChars: number;
  /** رسالة عربية جاهزة للعرض، أو null إن لم يحدث شيء يستحق التنبيه. */
  notice: string | null;
}

/**
 * ينظّف نصّ المستخدم قبل الإرسال.
 *
 * @param keepDiacritics مرّره true للأدوات التي **موضوعها** التشكيل —
 *        أداة تشكيلٍ تحذف التشكيل من مُدخَلها أداةٌ معطوبة.
 */
export function cleanInput(raw: string, keepDiacritics = false): CleanResult {
  if (!raw) return { text: '', truncated: false, removedChars: 0, notice: null };

  const before = raw.length;
  let t = raw;

  try {
    if (!keepDiacritics) t = stripDiacritics(t);
    t = t
      .replace(/[ \t ]+/g, ' ')      // فراغات متتابعة → واحد
      .replace(/\n{3,}/g, '\n\n')          // أكثر من سطرين فارغين → سطران
      .replace(/[ \t]+\n/g, '\n')          // فراغ آخر السطر
      .trim();
  } catch {
    t = raw.trim();
  }

  let truncated = false;
  if (t.length > MAX_INPUT_CHARS) {
    // نقصّ عند آخر فاصل جملة قبل الحدّ، لا في منتصف كلمة.
    const cut = t.slice(0, MAX_INPUT_CHARS);
    const lastStop = Math.max(cut.lastIndexOf('. '), cut.lastIndexOf('\n'), cut.lastIndexOf('؟'), cut.lastIndexOf('!'));
    t = lastStop > MAX_INPUT_CHARS * 0.6 ? cut.slice(0, lastStop + 1) : cut;
    truncated = true;
  }

  const removed = before - t.length;
  let notice: string | null = null;
  if (truncated) {
    notice = `النصّ أطول من ${MAX_INPUT_CHARS.toLocaleString('ar')} حرف، فأُرسل أوّله فقط. قسّمه إلى أجزاء لنتيجة أدقّ.`;
  }

  return { text: t, truncated, removedChars: removed, notice };
}

// ═══════════════════════════════════════════════════════════════════════
//  3) قصّ سجل المحادثة
// ═══════════════════════════════════════════════════════════════════════
export interface HistoryTurn { role: 'user' | 'assistant' | 'model'; content?: string; text?: string }

/**
 * يُرسل آخر دورتين إلى أربع فقط.
 *
 * ⚠️ العدد **زوجيّ دائماً**. سجلٌّ يبدأ بردّ المساعد بلا سؤاله يربك
 *    النموذج، وبعض المزوّدين يرفضه صراحةً. فنبدأ من رسالة مستخدم.
 */
export function trimHistory<T extends HistoryTurn>(history: T[], maxTurns = 4): T[] {
  if (!Array.isArray(history) || history.length === 0) return [];
  const n = Math.max(2, Math.min(maxTurns, 8));
  let out = history.slice(-n);
  // اضبط البداية على رسالة مستخدم
  while (out.length && out[0].role !== 'user') out = out.slice(1);
  return out;
}

// ═══════════════════════════════════════════════════════════════════════
//  4) سقف الإخراج
// ═══════════════════════════════════════════════════════════════════════
export type OutputMode = 'brief' | 'detailed';

/** الافتراضي مختصر. المفصّل لا يُفعَّل إلا باختيار المستخدم صراحةً. */
export const OUTPUT_LIMITS: Record<OutputMode, number> = {
  brief: 600,
  detailed: 2048,
};

export function maxTokensFor(mode: OutputMode = 'brief'): number {
  return OUTPUT_LIMITS[mode] ?? OUTPUT_LIMITS.brief;
}

// ═══════════════════════════════════════════════════════════════════════
//  5) تعليمات النظام — مختصرة وحازمة
// ═══════════════════════════════════════════════════════════════════════
/**
 * كل حرفٍ هنا يُرسل مع **كل** طلب. فالحشو هنا أغلى من الحشو في أي
 * مكانٍ آخر في التطبيق.
 *
 * وقاعدة منع التشكيل في الخرج لا تقلّ أهمية عن حذفه من الدخل: نموذجٌ
 * يُشكّل ردّه يُضاعف توكن الإخراج، وهو الأغلى عند أغلب المزوّدين.
 */
const BASE_AR = [
  'أجب بالعربية الفصحى.',
  'لا تستعمل حركات التشكيل إطلاقاً إلا إن طُلبت صراحةً.',
  'ابدأ بالجواب مباشرةً: لا مقدمات ولا مجاملات ولا خاتمة ولا تكرار للسؤال.',
].join(' ');

const BRIEF_AR = 'أوجز قدر الإمكان.';
const DETAILED_AR = 'فصّل بقدر ما تحتاجه الإجابة، بلا حشو.';

export function buildSystemPrompt(
  role: string | undefined,
  mode: OutputMode = 'brief',
  allowDiacritics = false,
): string {
  const parts = [role?.trim(), BASE_AR, mode === 'brief' ? BRIEF_AR : DETAILED_AR];
  if (allowDiacritics) {
    // نُلغي القاعدة صراحةً بدل حذفها، كي لا يرث النموذج تعليمةً متناقضة.
    parts.splice(1, 1, 'أجب بالعربية الفصحى. التشكيل مطلوب في هذه المهمة.');
  }
  return parts.filter(Boolean).join(' ');
}

// ═══════════════════════════════════════════════════════════════════════
//  6) تقدير التوكن
// ═══════════════════════════════════════════════════════════════════════
/**
 * تقدير تقريبي يكفي لخصم الرصيد قبل وصول العدّ الحقيقي من المزوّد.
 * العربية أكثف من الإنجليزية في ترميز أغلب النماذج: نحو 2.5 محرف
 * للتوكن مقابل 4 للإنجليزية. ونقدّر بالأعلى عمداً — تقديرٌ ناقص يعني
 * رصيداً سالباً، وتقديرٌ زائد يعني تحفّظاً يُصحَّح بعد الرد.
 */
export function estimateTokens(text: string): number {
  if (!text) return 0;
  const arabic = (text.match(/[؀-ۿ]/g)?.length ?? 0);
  const other = text.length - arabic;
  return Math.ceil(arabic / 2.5 + other / 4) + 1;
}

// ═══════════════════════════════════════════════════════════════════════
//  7) الذاكرة المؤقتة ومنع التكرار
// ═══════════════════════════════════════════════════════════════════════
const CACHE_MAX = 40;
const CACHE_TTL_MS = 30 * 60_000;

interface Entry { value: string; at: number }
const cache = new Map<string, Entry>();
/** الطلبات الجارية — يمنع إرسال الطلب نفسه مرّتين بضغطتين متتاليتين. */
const inFlight = new Map<string, Promise<string>>();

/** FNV-1a — سريع ويكفي لمفتاح ذاكرة؛ لا حاجة لتعمية هنا. */
function hashKey(...parts: (string | number | boolean | undefined)[]): string {
  const s = parts.map((p) => String(p ?? '')).join('\u0000');
  let h = 0x811c9dc5;
  for (let i = 0; i < s.length; i++) {
    h ^= s.charCodeAt(i);
    h = Math.imul(h, 0x01000193) >>> 0;
  }
  return h.toString(36) + ':' + s.length.toString(36);
}

export function cacheKey(prompt: string, system: string, mode: OutputMode, extra?: string): string {
  return hashKey(prompt, system, mode, extra);
}

/**
 * يُغلّف استدعاء الذكاء الاصطناعي بذاكرةٍ مؤقتة وحارس تزامن.
 *
 * فائدتان مختلفتان:
 *   • الذاكرة تمنع إعادة سؤالٍ طُرح قبل نصف ساعة.
 *   • حارس التزامن يمنع ضغطتين متتاليتين من إرسال طلبين — وهذا أهمّ،
 *     لأنه يحدث كثيراً ويُضاعف الاستهلاك فوراً.
 */
export async function withCache(
  key: string,
  run: () => Promise<string>,
  /**
   * false ⇒ حارس التزامن وحده بلا تخزين.
   *
   * المحادثة مثالُه: تخزين ردّ «مرحبا» ثم إعادته بعد عشر دقائق يجعل
   * المساعد يبدو معطوباً. لكنّ منع الضغطتين المتتاليتين من إرسال طلبين
   * مطلوبٌ فيها كما في غيرها — فالحارس يبقى والتخزين يسقط.
   */
  store = true,
): Promise<string> {
  const hit = store ? cache.get(key) : undefined;
  if (hit && Date.now() - hit.at < CACHE_TTL_MS) return hit.value;
  if (hit) cache.delete(key);

  const running = inFlight.get(key);
  if (running) return running;

  const p = (async () => {
    try {
      const value = await run();
      if (store && value?.trim()) {
        cache.set(key, { value, at: Date.now() });
        // LRU بسيط: Map يحفظ ترتيب الإدراج، فالأقدم أوّل مفتاح.
        while (cache.size > CACHE_MAX) {
          const oldest = cache.keys().next().value;
          if (oldest === undefined) break;
          cache.delete(oldest);
        }
      }
      return value;
    } finally {
      inFlight.delete(key);
    }
  })();

  inFlight.set(key, p);
  return p;
}

export function clearAiCache(): void {
  cache.clear();
  inFlight.clear();
}

export function cacheStats(): { entries: number; inFlight: number } {
  return { entries: cache.size, inFlight: inFlight.size };
}

// ═══════════════════════════════════════════════════════════════════════
//  8) توجيه المهمة
// ═══════════════════════════════════════════════════════════════════════
export type TaskWeight = 'light' | 'heavy';

/** المهامّ التي يكفيها النموذج الخفيف — وهي الأغلب. */
const LIGHT_FUNCTIONS = new Set([
  'summarize', 'shortSummary', 'classify', 'tag', 'rephrase', 'rewrite',
  'title', 'translate', 'correct', 'extractTasks', 'keywords', 'tts', 'stt',
]);

/**
 * يختار ثقل النموذج. الافتراضي خفيف — والثقيل لا يُطلب إلا لسببٍ بيّن:
 * المستخدم اختار الوضع المفصّل، أو الوظيفة نفسها معقّدة، أو النصّ طويل.
 */
export function routeTask(functionName: string, mode: OutputMode, inputLen = 0): TaskWeight {
  if (mode === 'detailed') return 'heavy';
  if (LIGHT_FUNCTIONS.has(functionName)) return 'light';
  if (inputLen > 3000) return 'heavy';
  return 'light';
}
