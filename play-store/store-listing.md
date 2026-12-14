# Play Store Listing — Notic Tahiro

Version: **1.12.0** · written from the shipped feature set, verified against
`src/components/` and `src/utils/` on 1 Dec 2026.

## Rules this copy follows

Play's metadata policy rejects listings that misrepresent the app. So:

- Every feature below exists in the build. Nothing aspirational.
- No testimonials, no review or rating quotes, no "#1" or "best" claims.
- No keyword stuffing, no competitor names, no emoji walls, no ALL CAPS.
- Offline is stated **with its exception**: notes work offline, AI needs a
  connection. An unqualified "works offline" would be a false claim.
- Cloud sync is described as device-to-device with a transfer code, which
  is what `cloudSync.ts` does. Not "cloud account".
- The ads badge is added by Play from the Contains-ads declaration, so the
  copy does not need to mention ads.

## Limits

| Field | Limit |
|---|---|
| App name | 30 characters |
| Short description | 80 characters |
| Full description | 4000 characters |

---

# العربية

## الاسم
```
Notic Tahiro — مفكرة ذكية
```

## الوصف القصير
```
ملاحظاتك وديونك وعاداتك ووقتك في تطبيق واحد. بلا حساب، وبلا إنترنت.
```

## الوصف الكامل
```
لا حساب. لا بريد إلكتروني. لا «سجّل الدخول للمتابعة».
تفتح التطبيق فتكتب.

Notic Tahiro مفكرة تفهم ما تكتبه، وتحمل ما تحتاجه فعلاً في يومك: ملاحظاتك ومشاريعك وديونك وميزانيتك وعاداتك ووقتك — في مكان واحد، لا في ستة تطبيقات متفرّقة.

◆ الذكاء الاصطناعي حيث تحتاجه، لا حيث يُزعجك
• مساعد يُلخّص ويُعيد الصياغة ويُرتّب ويُترجم ما كتبتَه
• اضغط الميكروفون وتكلّم، فيُفرَّغ كلامك نصّاً
• اسأل دفترك سؤالاً، فيُجيبك من ملاحظاتك أنت
• فقاعة عائمة فوق أي تطبيق: فكرة تمرّ فتُقيّدها بلمسة، بلا أن تُغلق ما أنت فيه
• إحاطة الصباح: ما ينتظرك اليوم في سطور
• استمع إلى ملاحظاتك بصوت تختاره

◆ دفترك يصير شبكة لا كومة
• اربط الملاحظات بـ [[اسم الملاحظة]]، فتتكوّن الروابط العكسية وحدها
• رسم معرفي يُظهر أفكارك وعلاقاتها، تتنقّل فيه بإصبعك
• لوحة أوامر، وبحث فوري، وقوالب جاهزة، وMarkdown كامل
• مشاركة أي نصّ من أي تطبيق مباشرةً إلى ملاحظة جديدة

◆ حياتك بالأرقام
• الدائن والمدين: مَن يدينك ومَن تدينه، وموعد كل أداء
• ورسائل تذكير يصوغها الذكاء الاصطناعي بلباقة — تختار لهجتها، وتُرسلها بواتساب أو رسالة أو مكالمة. ولا يُرسَل شيء وحده أبداً: القرار بيدك في كل مرة
• متتبّع مالي وميزانية شهرية
• تقسيم الفاتورة بين الأصدقاء بالقرش الواحد، بلا كسور ضائعة
• محوّل وحدات وعملات وقياسات

◆ وقتك وعاداتك
• استعمال الزمن: يومياً وأسبوعياً وشهرياً
• جدول زمني كجدول المدرسة
• عادات بسلاسل متابعة لا تنكسر
• سبرنت تركيز، وإحصاءات إنتاجية تُريك أين يذهب يومك
• مصفوفة قرار حين تتردّد بين خيارات
• قرعة حين يتعادل الكلّ

◆ خصوصيتك ليست ميزة إضافية
• ملاحظاتك على جهازك
• أقفل أي ملاحظة بكلمة سرّ: تشفير AES-GCM بمفتاح مشتقّ بمئة ألف دورة PBKDF2 — تشفير فعلي لا إخفاء
• نسخ احتياطي تلقائي على جهازك، تستعيده بلمسة
• زرّ واحد يمسح كل شيء: ملاحظاتك ونسخك وتسجيلاتك وتذكيراتك المجدولة
• انقل كل شيء إلى هاتف آخر برمز نقل تكتبه بنفسك
• يعمل بلا إنترنت — إلا ميزات الذكاء الاصطناعي، فهي تحتاج اتصالاً

◆ بأربع لغات كاملة
العربية والإنجليزية والإسبانية والصينية: واجهةً، وتواريخَ، وأرقاماً، وأصواتاً.

صُنع في تطوان، المغرب.
```

---

# English

## Name
```
Notic Tahiro — Smart Notes
```

## Short description
```
Notes, debts, habits and time in one app. No account. Works offline.
```

## Full description
```
No account. No email. No "sign in to continue."
You open it and you write.

Notic Tahiro is a notebook that understands what you write — and carries the rest of your day with it: notes, projects, debts, budget, habits and time. One app instead of six.

◆ AI where you need it, not where it nags
• An assistant that summarizes, rewrites, reorganizes and translates what you wrote
• Tap the mic and talk — your words come back as text
• Ask your notebook a question and get an answer from your own notes
• A floating bubble over any app: catch a passing thought in one tap without closing what you are doing
• Morning briefing: what is waiting for you today, in a few lines
• Listen to any note in a voice you choose

◆ Your notebook becomes a network, not a pile
• Link notes with [[note name]] and backlinks build themselves
• A knowledge graph of your ideas and how they connect, pannable with a finger
• Command palette, instant search, ready-made templates, full Markdown
• Share text from any app straight into a new note

◆ Your life in numbers
• Debts and credits: who owes you, who you owe, and when each one is due
• Plus reminder messages the AI writes diplomatically — you pick the tone, then send by WhatsApp, SMS or a call. Nothing is ever sent on its own; the decision is yours every time
• Finance tracker and monthly budget
• Split a bill with friends down to the last cent, with no rounding lost
• Converter for units, currencies and measures

◆ Your time and your habits
• Time usage: daily, weekly and monthly
• A timetable like the one from school
• Habit streaks that are worth keeping
• Focus sprints and productivity stats that show where your day actually goes
• A decision matrix for when you are torn between options
• A lucky draw for when everything ties

◆ Privacy is not a bonus feature here
• Your notes live on your device
• Lock any note with a password: AES-GCM encryption with a key derived through 100,000 PBKDF2 rounds — real encryption, not hiding
• Automatic on-device backups, restored in one tap
• One button erases everything: notes, backups, voice clips and scheduled reminders
• Move everything to another phone with a transfer code you type yourself
• Works offline — except the AI features, which need a connection

◆ Four complete languages
Arabic, English, Spanish and Chinese: interface, dates, numbers and voices.

Made in Tetouan, Morocco.
```

---

# Español

## Nombre
```
Notic Tahiro — Notas con IA
```

## Descripción corta
```
Notas, deudas, hábitos y tiempo en una app. Sin cuenta. Funciona sin red.
```

## Descripción completa
```
Sin cuenta. Sin correo. Sin «inicia sesión para continuar».
La abres y escribes.

Notic Tahiro es un cuaderno que entiende lo que escribes y además lleva el resto de tu día: notas, proyectos, deudas, presupuesto, hábitos y tiempo. Una app en lugar de seis.

◆ IA donde la necesitas, no donde molesta
• Un asistente que resume, reescribe, reorganiza y traduce lo que escribiste
• Pulsa el micrófono y habla: tus palabras vuelven como texto
• Pregunta a tu cuaderno y recibe una respuesta sacada de tus propias notas
• Una burbuja flotante sobre cualquier app: captura una idea de paso con un toque, sin cerrar lo que estabas haciendo
• Resumen matutino: lo que te espera hoy, en pocas líneas
• Escucha cualquier nota con la voz que elijas

◆ Tu cuaderno se vuelve una red, no un montón
• Enlaza notas con [[nombre de la nota]] y los retroenlaces se construyen solos
• Un grafo de conocimiento con tus ideas y sus conexiones, que recorres con el dedo
• Paleta de comandos, búsqueda instantánea, plantillas listas, Markdown completo
• Comparte texto desde cualquier app directamente a una nota nueva

◆ Tu vida en números
• Deudas y créditos: quién te debe, a quién debes y cuándo vence cada cosa
• Y mensajes de recordatorio que la IA redacta con diplomacia: eliges el tono y envías por WhatsApp, SMS o llamada. Nada se envía solo; la decisión es tuya cada vez
• Control financiero y presupuesto mensual
• Divide una cuenta entre amigos al último céntimo, sin redondeos perdidos
• Conversor de unidades, monedas y medidas

◆ Tu tiempo y tus hábitos
• Uso del tiempo: diario, semanal y mensual
• Un horario como el del colegio
• Rachas de hábitos que vale la pena mantener
• Sprints de concentración y estadísticas que muestran a dónde se va tu día
• Una matriz de decisión para cuando dudas entre opciones
• Un sorteo para cuando todo empata

◆ Aquí la privacidad no es un extra
• Tus notas viven en tu dispositivo
• Bloquea cualquier nota con contraseña: cifrado AES-GCM con una clave derivada en 100.000 rondas de PBKDF2 — cifrado real, no ocultación
• Copias de seguridad automáticas en el dispositivo, restaurables con un toque
• Un botón borra todo: notas, copias, clips de voz y recordatorios programados
• Pasa todo a otro teléfono con un código de transferencia que escribes tú
• Funciona sin conexión, salvo las funciones de IA, que necesitan red

◆ Cuatro idiomas completos
Árabe, inglés, español y chino: interfaz, fechas, números y voces.

Hecho en Tetuán, Marruecos.
```

---

# 中文

## 名称
```
Notic Tahiro — AI 智能笔记
```

## 简短说明
```
笔记、债务、习惯与时间，一个应用搞定。无需账号，离线可用。
```

## 完整说明
```
不需要账号。不需要邮箱。没有「登录后继续」。
打开就写。

Notic Tahiro 是一本读得懂你的笔记本，同时装下你一天里真正需要的东西：笔记、项目、债务、预算、习惯和时间。一个应用，而不是六个。

◆ AI 出现在你需要的地方，而不是来打扰你
• 助手可以总结、改写、整理和翻译你写下的内容
• 按住麦克风说话，你的话会变成文字
• 向你的笔记本提问，答案来自你自己的笔记
• 悬浮气泡覆盖在任何应用之上：一闪而过的想法，一点即存，无需退出当前界面
• 晨间简报：今天等着你的事，几行说完
• 用你选择的声音朗读任意笔记

◆ 你的笔记本会长成一张网，而不是一堆纸
• 用 [[笔记名称]] 建立链接，反向链接自动生成
• 知识图谱展示你的想法及其关联，用手指自由浏览
• 命令面板、即时搜索、现成模板、完整 Markdown
• 从任何应用分享文字，直接变成一条新笔记

◆ 用数字看你的生活
• 债务与应收：谁欠你、你欠谁、每一笔何时到期
• 还有由 AI 得体撰写的提醒消息——语气由你挑选，再通过 WhatsApp、短信或电话发出。绝不会自动发送，每一次都由你决定
• 财务记录与月度预算
• 和朋友分账精确到分，不丢任何零头
• 单位、货币与度量换算

◆ 你的时间与习惯
• 时间使用：按日、按周、按月
• 像学校课表那样的时间表
• 值得坚持的习惯连续记录
• 专注冲刺，以及告诉你一天去了哪里的效率统计
• 在多个选项之间犹豫时，用决策矩阵
• 实在不分高下时，抽签决定

◆ 在这里，隐私不是附加功能
• 你的笔记留在你的设备上
• 为任意笔记设置密码：AES-GCM 加密，密钥经 10 万轮 PBKDF2 派生——是真加密，不是隐藏
• 自动本地备份，一键还原
• 一个按钮清空一切：笔记、备份、语音片段和已排定的提醒
• 用你自己输入的转移码，把全部内容搬到另一台手机
• 离线可用——AI 功能除外，它们需要联网

◆ 四种完整语言
阿拉伯语、英语、西班牙语和中文：界面、日期、数字与语音。

制作于摩洛哥得土安。
```

---

## Keyword notes

Play ranks on the name, the short description and the full description.
Terms already carried naturally above, with no stuffing: smart notes, AI
notes, voice notes, transcription, debt tracker, budget, habit tracker,
timetable, knowledge graph, backlinks, markdown, offline notes, encrypted
notes, bill split, unit converter.

If a term has to be added later, put it in a sentence that says something
true. A list of bare keywords reads as spam to both reviewers and readers.

## What to update when the app changes

This file is copy, and copy goes stale faster than code. Re-check it
whenever a feature ships or is removed — a listing that promises something
the build no longer has is a misrepresentation, not an oversight.
