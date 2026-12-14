-- ═══════════════════════════════════════════════════════════════════════
-- Notic Tahiro — SQL Migration 003
-- الغرض: محفظة التوكن، الهدية اليومية، ومحطات إعلانات المكافأة
-- تشغيل في: Supabase Dashboard > SQL Editor
--
-- ── لماذا الرصيد هنا لا في الجهاز ──────────────────────────────────
--   رصيدٌ في localStorage يمنحه المستخدم لنفسه بسطرٍ واحد في مفتّش
--   المتصفّح، ويضيع عند إعادة التثبيت. والأخطر: إن أمكن تزويره فلن
--   يشاهد أحدٌ إعلاناً — وهي الإيرادات التي من أجلها بُنيت الميزة.
--
-- ── الهوية: معرّف جهاز لا حساب ─────────────────────────────────────
--   التطبيق بلا مصادقة، وdevice_sync مبنيّ على device_id، فنبني عليه.
--   ومعرّف الجهاز قابل للتزوير بمسح النسخة الاحتياطية — فمن يصرّ ينال
--   هديةً جديدة. مقبولٌ ما دامت مفاتيح المزوّدين مجانية: الثمن حدود
--   معدّل لا مال. والدفاع الحقيقي عن الإعلانات هو التحقّق من جانب
--   الخادم (SSV)، لا معرّف الجهاز.
--
-- ── سعر الطلب ──────────────────────────────────────────────────────
--   الطلب الواحد = 10 توكن في عملة التطبيق.
--   قياسٌ فعليّ: الطلب يكلّف ~500 توكن نموذج. فلو كان 1 لـ1 لكانت
--   هدية 1000 توكن **سؤالين اثنين** — تطبيقٌ يبدو معطّلاً ويُحذف في
--   أول جلسة. وبسعر 10: الهدية 100 سؤال، والمحطات الخمس 250 سؤالاً،
--   وأرقام الرسومات (100/250/450/700/1000) تبقى كما صُمّمت حرفاً بحرف.
-- ═══════════════════════════════════════════════════════════════════════

-- ─── 1) المحفظة ───────────────────────────────────────────────────────
create table if not exists public.token_wallets (
  device_id        uuid        primary key,
  balance          int         not null default 0,
  lifetime_earned  int         not null default 0,
  lifetime_spent   int         not null default 0,
  welcome_granted  boolean     not null default false,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);

-- دفاعيّ: "create table if not exists" يتجاهل جدولاً قائماً بأعمدة
-- ناقصة ولا يُضيف شيئاً. كل سطرٍ هنا يُعيد تشغيله آمناً.
alter table public.token_wallets add column if not exists balance         int not null default 0;
alter table public.token_wallets add column if not exists lifetime_earned int not null default 0;
alter table public.token_wallets add column if not exists lifetime_spent  int not null default 0;
alter table public.token_wallets add column if not exists welcome_granted boolean not null default false;
alter table public.token_wallets add column if not exists updated_at      timestamptz not null default now();
-- الهدية اليومية: تاريخ آخر منحة. عمودٌ منطقيّ لا يكفي — لا يُفرّق بين
-- «مُنحت» و«مُنحت اليوم». و null يعني لم تُمنح قطّ.
alter table public.token_wallets add column if not exists last_grant_day  date;

-- الرصيد لا يكون سالباً أبداً — حارسٌ على مستوى القاعدة لا الكود.
do $$ begin
  alter table public.token_wallets add constraint token_balance_non_negative check (balance >= 0);
exception when duplicate_object then null; end $$;

-- ─── 2) سجلّ الحركات ──────────────────────────────────────────────────
-- كل تغيّرٍ في الرصيد يُسجَّل. بدونه لا يمكن الإجابة عن «أين ذهب رصيدي؟»
-- ولا كشف تزويرٍ لو حدث.
create table if not exists public.token_ledger (
  id             bigserial   primary key,
  device_id      uuid        not null,
  delta          int         not null,
  reason         text        not null,
  balance_after  int         not null,
  created_at     timestamptz not null default now()
);

create index if not exists idx_ledger_device_created
  on public.token_ledger (device_id, created_at desc);

-- ─── 3) محطات الإعلانات ───────────────────────────────────────────────
-- المفتاح الأساسي (device_id, day, station) يفعل ثلاثة أشياء معاً:
--   • يمنع المطالبة بالمحطة نفسها مرّتين في اليوم (تكرار = خطأ لا ربح)
--   • يُنفّذ التجدّد اليومي بلا مهمّة تنظيف: يومٌ جديد ⇒ مفاتيح جديدة
--   • يجعل فحص التتابع استعلاماً واحداً
create table if not exists public.ad_stations (
  device_id   uuid        not null,
  day         date        not null,
  station     int         not null check (station between 1 and 5),
  reward      int         not null,
  claimed_at  timestamptz not null default now(),
  primary key (device_id, day, station)
);

-- ─── 4) تفعيل RLS ─────────────────────────────────────────────────────
-- لا يقرأ المستخدمون ولا يكتبون مباشرةً. كل شيء عبر الدوال أدناه،
-- التي تُستدعى من Edge Function بمفتاح service_role.
alter table public.token_wallets enable row level security;
alter table public.token_ledger  enable row level security;
alter table public.ad_stations   enable row level security;

-- ─── 5) الدوال ────────────────────────────────────────────────────────

-- جوائز المحطات. دالةٌ لا جدول: قيمٌ ثابتة لا تتغيّر بتشغيل الهجرة.
create or replace function public.station_reward(p_station int)
returns int language sql immutable as $$
  select case p_station
    when 1 then 100 when 2 then 250 when 3 then 450
    when 4 then 700 when 5 then 1000 else 0 end;
$$;

-- يضمن وجود المحفظة. يُستدعى من كل دالةٍ أخرى.
create or replace function public.ensure_wallet(p_device uuid)
returns void language sql security definer
set search_path = public as $$
  insert into public.token_wallets (device_id) values (p_device)
  on conflict (device_id) do nothing;
$$;

-- ─── الهدية اليومية: 1000 توكن كل 24 ساعة ────────────────────────────
-- ⚠️ «كل 24 ساعة» تُنفَّذ بيوم تقويمي (current_date) لا بفارق 24 ساعة
--    من آخر منحة. الفرق ليس شكلياً: لو كان فارقاً زمنياً لانزاح موعد
--    الهدية كل يوم بقدر تأخّر المستخدم — من التاسعة صباحاً إلى الحادية
--    عشرة فالواحدة — حتى يصير في وقتٍ لا يفتح فيه التطبيق فيفقد يوماً.
--    وباليوم التقويمي تُتاح الهدية كل صباحٍ في موعدٍ ثابت.
--
-- ⚠️ ومنطقة اليوم هي منطقة الخادم (UTC في Supabase). فمستخدمٌ في
--    المغرب (UTC+0 شتاءً) يتجدّد يومه منتصف الليل محلياً. وهذا مقصود:
--    منطقة الجهاز يغيّرها المستخدم بلمستين، فتصير الهدية بلا حدّ.
create or replace function public.grant_daily(p_device uuid)
returns jsonb language plpgsql security definer
set search_path = public as $$
declare v_bal int; v_first boolean;
begin
  perform public.ensure_wallet(p_device);

  select not welcome_granted into v_first
    from public.token_wallets where device_id = p_device;

  -- الشرط داخل UPDATE لا قبله: فحصٌ ثم تحديثٌ في جملتين يسمح لطلبين
  -- متزامنين بالمرور كلاهما، فتُمنح الهدية مرّتين في اليوم نفسه.
  update public.token_wallets
     set last_grant_day  = current_date,
         welcome_granted = true,
         balance         = balance + 1000,
         lifetime_earned = lifetime_earned + 1000,
         updated_at      = now()
   where device_id = p_device
     and (last_grant_day is null or last_grant_day < current_date)
   returning balance into v_bal;

  if v_bal is null then
    select balance into v_bal from public.token_wallets where device_id = p_device;
    return jsonb_build_object('granted', false, 'balance', v_bal, 'amount', 0, 'first', false);
  end if;

  insert into public.token_ledger (device_id, delta, reason, balance_after)
  values (p_device, 1000, case when v_first then 'welcome' else 'daily' end, v_bal);

  return jsonb_build_object('granted', true, 'balance', v_bal, 'amount', 1000,
                            'first', coalesce(v_first, false));
end; $$;

-- غلافٌ باسمها القديم: نسخة التطبيق المنشورة قد تنادي grant_welcome،
-- وحذفُه يُفشل كل أجهزتها حتى تُحدَّث من المتجر — وهو انتظارُ أسابيع.
create or replace function public.grant_welcome(p_device uuid)
returns jsonb language sql security definer
set search_path = public as $$
  select public.grant_daily(p_device);
$$;

-- ─── الخصم ────────────────────────────────────────────────────────────
create or replace function public.spend_tokens(p_device uuid, p_amount int, p_reason text)
returns jsonb language plpgsql security definer
set search_path = public as $$
declare v_bal int;
begin
  if p_amount is null or p_amount <= 0 then
    return jsonb_build_object('ok', false, 'error', 'bad_amount');
  end if;

  perform public.ensure_wallet(p_device);

  -- الشرط داخل UPDATE: فحصٌ منفصل يسمح لطلبين متزامنين بأن يمرّا
  -- برصيدٍ يكفي أحدهما، فينتهيان برصيدٍ سالب.
  update public.token_wallets
     set balance        = balance - p_amount,
         lifetime_spent = lifetime_spent + p_amount,
         updated_at     = now()
   where device_id = p_device and balance >= p_amount
   returning balance into v_bal;

  if v_bal is null then
    select balance into v_bal from public.token_wallets where device_id = p_device;
    return jsonb_build_object('ok', false, 'error', 'insufficient', 'balance', coalesce(v_bal, 0));
  end if;

  insert into public.token_ledger (device_id, delta, reason, balance_after)
  values (p_device, -p_amount, coalesce(p_reason, 'spend'), v_bal);

  return jsonb_build_object('ok', true, 'balance', v_bal, 'spent', p_amount);
end; $$;

-- ─── المطالبة بمحطة إعلان ─────────────────────────────────────────────
-- ⚠️ التتابع يُفرض هنا في الخادم، لا في الواجهة. إخفاء زرٍّ في الواجهة
--    ليس قاعدة — من يستدعي الرابط مباشرةً يتخطّاه.
create or replace function public.claim_ad_station(p_device uuid, p_station int)
returns jsonb language plpgsql security definer
set search_path = public as $$
declare v_today date := current_date; v_reward int; v_bal int; v_done int;
begin
  if p_station is null or p_station < 1 or p_station > 5 then
    return jsonb_build_object('ok', false, 'error', 'bad_station');
  end if;

  perform public.ensure_wallet(p_device);

  -- التتابع: المحطة N تحتاج N-1 مُطالَباً بها **اليوم**.
  if p_station > 1 then
    select count(*) into v_done
      from public.ad_stations
     where device_id = p_device and day = v_today and station = p_station - 1;
    if v_done = 0 then
      return jsonb_build_object('ok', false, 'error', 'out_of_order', 'need', p_station - 1);
    end if;
  end if;

  v_reward := public.station_reward(p_station);

  -- المفتاح الأساسي يمنع التكرار. on conflict do nothing ثم فحص
  -- عدد الصفوف: إدراجٌ لم يحدث ⇒ مُطالَبٌ بها سلفاً.
  insert into public.ad_stations (device_id, day, station, reward)
  values (p_device, v_today, p_station, v_reward)
  on conflict (device_id, day, station) do nothing;

  if not found then
    select balance into v_bal from public.token_wallets where device_id = p_device;
    return jsonb_build_object('ok', false, 'error', 'already_claimed', 'balance', v_bal);
  end if;

  update public.token_wallets
     set balance         = balance + v_reward,
         lifetime_earned = lifetime_earned + v_reward,
         updated_at      = now()
   where device_id = p_device
   returning balance into v_bal;

  insert into public.token_ledger (device_id, delta, reason, balance_after)
  values (p_device, v_reward, 'ad:station:' || p_station, v_bal);

  return jsonb_build_object('ok', true, 'balance', v_bal, 'reward', v_reward, 'station', p_station);
end; $$;

-- ─── حالة المحفظة ─────────────────────────────────────────────────────
-- استدعاءٌ واحد يعطي الواجهة كل ما ترسمه: الرصيد، والمحطات المُطالَب
-- بها اليوم، والمحطة التالية المتاحة.
create or replace function public.get_wallet(p_device uuid)
returns jsonb language plpgsql security definer
set search_path = public as $$
declare v_bal int; v_welcome boolean; v_claimed int[]; v_next int;
        v_last date; v_gift boolean;
begin
  perform public.ensure_wallet(p_device);

  select balance, welcome_granted, last_grant_day
    into v_bal, v_welcome, v_last
    from public.token_wallets where device_id = p_device;

  -- هل هدية اليوم متاحة؟ الواجهة ترسم بها الإشعار.
  v_gift := (v_last is null or v_last < current_date);

  select coalesce(array_agg(station order by station), '{}')
    into v_claimed
    from public.ad_stations
   where device_id = p_device and day = current_date;

  v_next := coalesce(array_length(v_claimed, 1), 0) + 1;
  if v_next > 5 then v_next := null; end if;

  return jsonb_build_object(
    'balance',        v_bal,
    'welcomeGranted', v_welcome,
    'dailyGiftReady', v_gift,
    'dailyGift',      1000,
    'claimedToday',   to_jsonb(v_claimed),
    'nextStation',    v_next,
    'rewards',        jsonb_build_array(100, 250, 450, 700, 1000)
  );
end; $$;

-- ═══════════════════════════════════════════════════════════════════════
-- انتهى — تحقّق بـ:
--   select public.get_wallet('00000000-0000-0000-0000-000000000001');
-- ═══════════════════════════════════════════════════════════════════════
