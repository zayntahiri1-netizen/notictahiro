/**
 * providers.ts — توليفة مزوّدي الذكاء الاصطناعي
 * ══════════════════════════════════════════════════════════════════════
 * يجرّب المزوّدين بالترتيب حتى يستجيب أحدهم. وGemini ليس هنا: يبقى في
 * index.ts كما هو، ويُستدعى حين تفشل هذه السلسلة كلّها. وهذا مقصود —
 * المسار العامل اليوم يبقى سليماً حتى لو كان في هذا الملف عطب.
 *
 * ── لماذا هذا الترتيب ──────────────────────────────────────────────
 * رُتِّبوا بالسعة اليومية الحقيقية لا بالاسم. والأرقام من ديسمبر 2026:
 *
 *   1) Groq        — 14,400 طلب/يوم على llama-3.1-8b-instant،
 *                    ومليونا توكن/يوم على qwen3.8-27b. الأضخم والأسرع.
 *   2) Cloudflare  — 10,000 نيورون/يوم. مؤكَّد المجانية.
 *   3) Mistral     — 500K توكن/دقيقة، لكن تقارير ديسمبر 2026 تقول إن
 *                    الطبقة المجانية أُنهيت. إن ردّ 401 أُسقط تلقائياً.
 *   4) OpenRouter  — **50 طلباً يومياً فقط** بلا رصيد مشترى. ولهذا هو
 *                    رابعاً لا ثانياً: لو كان ثانياً لنفد في دقائق، ثم
 *                    أضاف جولةً ضائعة إلى كل طلبٍ بعده طوال اليوم.
 *   5) Gemini      — في index.ts، آخر الصفّ كما طُلب.
 *
 * ── حارس التبريد: أهمّ ما في هذا الملف ────────────────────────────
 * مزوّد ردّ 401 (مفتاح خاطئ) أو 402 (رصيد نفد) أو 429 (تجاوز الحدّ)
 * سيردّ الشيء نفسه في الطلب التالي بعد ثانية. وبلا ذاكرةٍ لذلك يدفع
 * **كل** مستخدم ثمن جولةٍ ضائعة، في كل طلب، طوال اليوم.
 * فنُسجّل الفشل ونتخطّى المزوّد مدّةً تتناسب مع سببه.
 *
 * ⚠️ الذاكرة في نطاق الوحدة، أي أنها تعيش بعمر نسخة الدالة (isolate)
 *    وتضيع عند إعادة تشغيلها. وهذا مقبول: الأسوأ أن نُعيد المحاولة
 *    مرّةً بلا داعٍ بعد إعادة تشغيل، لا أن نُعطّل مزوّداً سليماً أبداً.
 */

export type Task = 'light' | 'heavy';

export interface ChatMessage {
  role: 'user' | 'assistant' | 'system';
  content: string;
}

export interface TextResult {
  text: string;
  provider: string;
  model: string;
  promptTokens: number;
  completionTokens: number;
}

export interface SttResult {
  text: string;
  provider: string;
  model: string;
}

// ─── حارس التبريد ──────────────────────────────────────────────────────
const coolDown = new Map<string, number>();

/** مدّة التبريد بحسب سبب الفشل — لا رقم واحد لكل الأسباب. */
function coolMsFor(status: number): number {
  if (status === 401 || status === 403) return 30 * 60_000; // مفتاح خاطئ: طويلة
  if (status === 402) return 60 * 60_000;                   // رصيد نفد: أطول
  if (status === 429) return 5 * 60_000;                    // حدّ معدّل: قصيرة
  if (status >= 500) return 60_000;                         // عطل مؤقت: دقيقة
  return 2 * 60_000;
}

function isCooling(name: string): boolean {
  const until = coolDown.get(name);
  if (until === undefined) return false;
  if (Date.now() >= until) { coolDown.delete(name); return false; }
  return true;
}

function markDown(name: string, status: number): void {
  coolDown.set(name, Date.now() + coolMsFor(status));
  console.warn(`[providers] ${name} معطَّل ${Math.round(coolMsFor(status) / 60000)}د (HTTP ${status})`);
}

/** للتشخيص — يُعرض في ترويسة الاستجابة. */
export function coolingNow(): string[] {
  const out: string[] = [];
  for (const [k, v] of coolDown) if (Date.now() < v) out.push(k);
  return out;
}

// ─── مهلة لكل محاولة ───────────────────────────────────────────────────
// بلا مهلة، مزوّدٌ بطيء يحبس الطلب حتى تنتهي مهلة الدالة كلها، فلا يصل
// المستخدم إلى المزوّد التالي أصلاً. وهذا أسوأ من غياب السلسلة.
const ATTEMPT_MS = 20_000;

async function fetchWithTimeout(url: string, init: RequestInit): Promise<Response> {
  const ctl = new AbortController();
  const t = setTimeout(() => ctl.abort(), ATTEMPT_MS);
  try {
    return await fetch(url, { ...init, signal: ctl.signal });
  } finally {
    clearTimeout(t);
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  تعريف المزوّدين
// ═══════════════════════════════════════════════════════════════════════
interface Provider {
  name: string;
  /** المفتاح من البيئة — غيابه يعني تخطّي المزوّد بلا محاولة. */
  key(): string | undefined;
  /** النموذج بحسب ثقل المهمة. */
  model(task: Task): string;
  url(model: string): string;
  headers(key: string): Record<string, string>;
  /** جسم الطلب. كلّهم متوافقون مع OpenAI عدا Cloudflare. */
  bodyFor(model: string, msgs: ChatMessage[], maxTokens: number, temp: number, jsonMode: boolean): unknown;
  /** استخراج النصّ وعدّ التوكن من الاستجابة. */
  parse(data: Record<string, unknown>): { text: string; pt: number; ct: number };
}

/** قارئ استجابة OpenAI القياسية — يشترك فيه ثلاثة مزوّدين. */
function parseOpenAI(data: Record<string, unknown>) {
  const choices = data.choices as Array<Record<string, unknown>> | undefined;
  const msg = choices?.[0]?.message as Record<string, unknown> | undefined;
  const usage = (data.usage ?? {}) as Record<string, number>;
  return {
    text: typeof msg?.content === 'string' ? msg.content : '',
    pt: usage.prompt_tokens ?? 0,
    ct: usage.completion_tokens ?? 0,
  };
}

function openAIBody(model: string, msgs: ChatMessage[], maxTokens: number, temp: number, jsonMode: boolean) {
  const b: Record<string, unknown> = {
    model,
    messages: msgs,
    max_tokens: maxTokens,
    temperature: temp,
  };
  if (jsonMode) b.response_format = { type: 'json_object' };
  return b;
}

const PROVIDERS: Provider[] = [
  // ─── 1) Groq ────────────────────────────────────────────────────────
  {
    name: 'groq',
    key: () => Deno.env.get('GROQ_API_KEY'),
    // qwen3.8-27b يمنح مليونَي توكن يومياً — أضخم ميزانية في التوليفة،
    // فهو للمهامّ الثقيلة. و8b-instant يمنح 14,400 طلباً فيُحمل الخفيف.
    model: (t) => (t === 'heavy' ? 'qwen/qwen3.8-27b' : 'llama-3.1-8b-instant'),
    url: () => 'https://api.groq.com/openai/v1/chat/completions',
    headers: (k) => ({ 'Content-Type': 'application/json', Authorization: `Bearer ${k}` }),
    bodyFor: openAIBody,
    parse: parseOpenAI,
  },

  // ─── 2) Cloudflare Workers AI ───────────────────────────────────────
  // الوحيد غير المتوافق مع OpenAI: المسار يحمل معرّف الحساب واسم
  // النموذج، والاستجابة ملفوفة في result.
  {
    name: 'cloudflare',
    key: () => Deno.env.get('CLOUDFLARE_AI_TOKEN'),
    model: (t) =>
      t === 'heavy'
        ? '@cf/meta/llama-4-scout-17b-16e-instruct'
        : '@cf/meta/llama-3.3-70b-instruct-fp8-fast',
    url: (m) => {
      const acc = Deno.env.get('CLOUDFLARE_ACCOUNT_ID') ?? '';
      return `https://api.cloudflare.com/client/v4/accounts/${acc}/ai/run/${m}`;
    },
    headers: (k) => ({ 'Content-Type': 'application/json', Authorization: `Bearer ${k}` }),
    bodyFor: (_m, msgs, maxTokens, temp) => ({ messages: msgs, max_tokens: maxTokens, temperature: temp }),
    parse: (data) => {
      const r = (data.result ?? {}) as Record<string, unknown>;
      const usage = (r.usage ?? {}) as Record<string, number>;
      return {
        text: typeof r.response === 'string' ? r.response : '',
        pt: usage.prompt_tokens ?? 0,
        ct: usage.completion_tokens ?? 0,
      };
    },
  },

  // ─── 3) Mistral ─────────────────────────────────────────────────────
  // تقارير ديسمبر 2026 تقول إن المجانية أُنهيت. إن كان كذلك ردّ 401/402
  // مرّةً واحدة ثم أُسقط ساعةً كاملة — فلا يكلّف إلا جولةً واحدة في الساعة.
  {
    name: 'mistral',
    key: () => Deno.env.get('MISTRAL_API_KEY'),
    model: (t) => (t === 'heavy' ? 'mistral-small-latest' : 'ministral-8b-2512'),
    url: () => 'https://api.mistral.ai/v1/chat/completions',
    headers: (k) => ({ 'Content-Type': 'application/json', Authorization: `Bearer ${k}` }),
    bodyFor: openAIBody,
    parse: parseOpenAI,
  },

  // ─── 4) OpenRouter ──────────────────────────────────────────────────
  // 50 طلباً يومياً بلا رصيد. شبكة أمانٍ رفيعة، لا عمود.
  {
    name: 'openrouter',
    key: () => Deno.env.get('OPENROUTER_API_KEY'),
    model: (t) => (t === 'heavy' ? 'google/gemma-4-31b-it:free' : 'nvidia/nemotron-3.5-lightning:free'),
    url: () => 'https://openrouter.ai/api/v1/chat/completions',
    headers: (k) => ({
      'Content-Type': 'application/json',
      Authorization: `Bearer ${k}`,
      // OpenRouter يطلبهما لنسب الاستخدام؛ غيابهما لا يمنع لكنه يُضعف الأولوية.
      'HTTP-Referer': 'https://notictahiro.web.app',
      'X-Title': 'Notic Tahiro',
    }),
    bodyFor: openAIBody,
    parse: parseOpenAI,
  },
];

// ═══════════════════════════════════════════════════════════════════════
//  توليد النصّ
// ═══════════════════════════════════════════════════════════════════════
/**
 * يجرّب المزوّدين بالترتيب. يُرجع null إن فشلوا جميعاً — وعندها يتولّى
 * Gemini في index.ts.
 *
 * ⚠️ لا يرمي أبداً. أي خطأ غير متوقّع يعني الانتقال للتالي، لا انهيار
 *    الطلب كلّه — فالسلسلة قيمتها في أنها لا تنكسر.
 */
export async function generateText(
  msgs: ChatMessage[],
  opts: { task: Task; maxTokens: number; temperature: number; jsonMode: boolean },
): Promise<TextResult | null> {
  const tried: string[] = [];

  for (const p of PROVIDERS) {
    const key = p.key();
    if (!key) continue;              // لا مفتاح → لا محاولة
    if (isCooling(p.name)) continue; // معطَّل مؤقتاً

    const model = p.model(opts.task);
    tried.push(p.name);

    try {
      const res = await fetchWithTimeout(p.url(model), {
        method: 'POST',
        headers: p.headers(key),
        body: JSON.stringify(p.bodyFor(model, msgs, opts.maxTokens, opts.temperature, opts.jsonMode)),
      });

      if (!res.ok) {
        markDown(p.name, res.status);
        continue;
      }

      const data = await res.json() as Record<string, unknown>;
      const { text, pt, ct } = p.parse(data);

      // استجابة ناجحة بنصٍّ فارغ ليست نجاحاً. تحدث مع حجب المحتوى أو
      // مع شكل استجابة تغيّر. نمرّ للتالي بدل إعطاء المستخدم فراغاً.
      if (!text.trim()) {
        console.warn(`[providers] ${p.name} ردّ 200 بنصّ فارغ → التالي`);
        continue;
      }

      console.log(`[providers] ✅ ${p.name}/${model} (جُرِّب: ${tried.join(' → ')})`);
      return { text, provider: p.name, model, promptTokens: pt, completionTokens: ct };
    } catch (e) {
      // AbortError = تجاوز المهلة. غيره = شبكة أو شكل غير متوقّع.
      const why = (e as Error)?.name === 'AbortError' ? 'مهلة' : String(e).slice(0, 80);
      console.warn(`[providers] ${p.name} فشل (${why}) → التالي`);
      markDown(p.name, 500);
    }
  }

  console.warn(`[providers] فشل الجميع (${tried.join(' → ') || 'لا أحد'}) → Gemini`);
  return null;
}

// ═══════════════════════════════════════════════════════════════════════
//  تحويل الصوت إلى نصّ
// ═══════════════════════════════════════════════════════════════════════
/**
 * Groq Whisper أولاً: 2,000 طلب يومياً و25 ميغابايت للملف، وهو أسرع
 * نسخة Whisper متاحة. ثم Cloudflare. ثم Gemini في index.ts.
 *
 * Mistral وOpenRouter ليسا هنا: لا تفريغ صوتياً مجانياً موثوقاً فيهما،
 * ومحاولتهما جولةٌ ضائعة مضمونة.
 */
export async function transcribe(
  audioB64: string,
  mimeType: string,
  languageHint?: string,
): Promise<SttResult | null> {
  const bytes = decodeB64(audioB64);
  if (!bytes) return null;

  // ─── Groq ───────────────────────────────────────────────────────────
  const groqKey = Deno.env.get('GROQ_API_KEY');
  if (groqKey && !isCooling('groq-stt')) {
    try {
      const fd = new FormData();
      fd.append('file', new Blob([bytes], { type: mimeType || 'audio/webm' }), 'audio.webm');
      fd.append('model', 'whisper-large-v3-turbo');
      fd.append('response_format', 'json');
      // temperature 0 — التوثيق يوصي بإبقائها على الافتراضي.
      if (languageHint) fd.append('language', languageHint);

      const res = await fetchWithTimeout('https://api.groq.com/openai/v1/audio/transcriptions', {
        method: 'POST',
        headers: { Authorization: `Bearer ${groqKey}` }, // بلا Content-Type: FormData يضبط الحدّ بنفسه
        body: fd,
      });

      if (res.ok) {
        const d = await res.json() as { text?: string };
        if (d.text?.trim()) {
          console.log('[providers] ✅ groq/whisper-large-v3-turbo');
          return { text: d.text, provider: 'groq', model: 'whisper-large-v3-turbo' };
        }
      } else {
        markDown('groq-stt', res.status);
      }
    } catch (e) {
      console.warn(`[providers] groq-stt فشل: ${String(e).slice(0, 80)}`);
      markDown('groq-stt', 500);
    }
  }

  // ─── Cloudflare ─────────────────────────────────────────────────────
  const cfKey = Deno.env.get('CLOUDFLARE_AI_TOKEN');
  const cfAcc = Deno.env.get('CLOUDFLARE_ACCOUNT_ID');
  if (cfKey && cfAcc && !isCooling('cf-stt')) {
    try {
      const res = await fetchWithTimeout(
        `https://api.cloudflare.com/client/v4/accounts/${cfAcc}/ai/run/@cf/openai/whisper-large-v3-turbo`,
        {
          method: 'POST',
          headers: { 'Content-Type': 'application/octet-stream', Authorization: `Bearer ${cfKey}` },
          body: bytes,
        },
      );
      if (res.ok) {
        const d = await res.json() as { result?: { text?: string } };
        const t = d.result?.text;
        if (t?.trim()) {
          console.log('[providers] ✅ cloudflare/whisper-large-v3-turbo');
          return { text: t, provider: 'cloudflare', model: '@cf/openai/whisper-large-v3-turbo' };
        }
      } else {
        markDown('cf-stt', res.status);
      }
    } catch (e) {
      console.warn(`[providers] cf-stt فشل: ${String(e).slice(0, 80)}`);
      markDown('cf-stt', 500);
    }
  }

  return null; // → Gemini
}

/** base64 → بايتات. يحتمل صيغة data: URL ويُرجع null بدل أن يرمي. */
function decodeB64(b64: string): Uint8Array | null {
  try {
    const clean = b64.includes(',') ? b64.slice(b64.indexOf(',') + 1) : b64;
    const bin = atob(clean);
    const out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  } catch {
    return null;
  }
}
