# Відомі проблеми безпеки — ARCHI

> Нумерація: другий розділ «7» (вʼю `archi_report_today`) перейменовано на «7б» аудитом документації 29.10.2026, щоб посилання «SECURITY п. 7» однозначно вели на відкритий доступ до бота.

Факти, перевірені прямо в коді 13.09.2026. Не пом'якшено, не приховано.

## 1. 🔴 Telegram bot token у коді, репозиторій публічний

**Стан на 25.10.2026 (перевірено по живому workflow `cc94785c`, CTO checkpoint 25.10.2026, #4):**
- У живому n8n токен бота лежить літералом в **одному** вузлі — `M: Send Project Picker` (`httpRequest` на Telegram Bot API; URL має вигляд `.../bot<TOKEN>/sendMessage`, n8n-нода `telegram` не приймає динамічну клавіатуру цілим виразом).
- Три вузли `Validate InitData`, `WR-Render: Validate InitData`, `Xlsx: Validate InitData` токена **не мають**: підпис Telegram Mini App `initData` перевіряється публічним ключем Telegram (Ed25519, `crypto.verify`), у коді лише номер бота `BOT_ID` (не секрет). Це змінює історичний опис нижче («у ТРЬОХ нодах») — токен у цих вузлах більше не потрібен.
- Файл `workflows/DEMO_Archi_Agent_Core.json` у репозиторії **має містити заглушку** `<TELEGRAM_BOT_TOKEN>`, а не живий токен. **Правило експорту:** після `get_workflow_details` і до коміту замінити літерал токена на `<TELEGRAM_BOT_TOKEN>` (у вузлі `M: Send Project Picker` і в копії `activeVersion`), потім перевірити: `grep -E "[0-9]{8,}:AA[A-Za-z0-9_-]{30,}"` по репозиторію має повернути 0 рядків.

**Інцидент 17–25.10.2026 (Факт, перевірено `git log -S`):** при експортах workflow починаючи з коміту `c8a0f2a` (17.10.2026) і далі (`456c8f8` 18.10.2026 та наступні) у репозиторій потрапив **чинний** токен (не недійсний, як у запису 09.10.2026) — у двох місцях `workflows/DEMO_Archi_Agent_Core.json` (вузол і копія `activeVersion`). Заглушку, встановлену 09.10.2026, при експорті не відновлювали. Цим комітом токен із HEAD прибрано (заглушка), **але він лишається в публічній git-історії** (коміти з 17.10.2026). Чинний токен слід вважати скомпрометованим. Ротація (BotFather → Revoke → новий токен у `M: Send Project Picker`) — **рішення власника**; без нього токен не змінювався. [Припущення] GitHub secret-scanning міг вже відреагувати — потребує перевірки в налаштуваннях репозиторію.

**Рішення власника (13.09.2026, повторно підтверджено):** попередній токен НЕ ротувався («ризик постійного витоку прийнятий назавжди»). Це рішення стосувалось токена, що був тоді в коді. 09.10.2026 цей літерал виявився недійсним (Telegram 401) і замінений чинним токеном власника; відтоді діє політика «у репозиторії — заглушка». **Рішення власника 03.11.2026 (`CLAUDE.md` п. 25, 26): ризик приймається; ротація токена і перенесення його в сховище секретів n8n (credential) — останній крок розробки перед презентацією продукту першому клієнтові**; на клієнта — окремий бот; репозиторій — приватний (дія власника). Рішення «не ротувати» від 13.09 стосувалось старого токена. Статус виконання: токен **не ротовано** (за рішенням власника до останнього кроку); приватність репозиторію — **не підтверджено**. Раніше стояло: чи поширюється «не ротувати» на чинний токен після інциденту 17–25.10 — **питання власнику** (CLAUDE.md «Заборонено» забороняє ротацію без його рішення).

Історичний запис (13.09–04.10.2026): старий токен `8813476306:AAG…` (замасковано; недійсний з 09.10.2026) лежав літералом у `Validate InitData`, `WR-Render: Validate InitData` і `M: Send Project Picker`. Рішення власника 13.09.2026 — «запушити як є в публічний репозиторій, ризик прийнято свідомо».

## 2. 🔴 Weekly Render Data Webhook без авторизації (регресія)

**Факт:** `Weekly Render Data Webhook` (`demo-archi-weekly-render-data`)
підключений напряму до `Fetch All Project Metrics`, минаючи ноди
`WR-Render: Validate InitData` / `WR-Render: Is Valid InitData` — вони є у
workflow, але нічого на них не веде (мертві, orphaned). Будь-хто, хто знає
URL, отримує дані по всіх 10 проєктах без Telegram-авторизації.

Оригінальний `MiniApp Data Webhook` (owner view) підключений правильно —
перевірено окремо, там `Validate InitData → Is Valid InitData → Read DEMO
Flat` в одному ланцюгу.

**Статус: ВИПРАВЛЕНО 13.09.2026.** У живому workflow видалено пряме
з'єднання `Weekly Render Data Webhook → Fetch All Project Metrics` і
підключено через `WR-Render: Validate InitData → Is Valid InitData`,
так само як в оригінальному `MiniApp Data Webhook`. Опубліковано
(`activeVersionId eeba13e1-5e89-43d4-b3a6-0b1b38b80d26`).

Перевірено двома реальними виконаннями workflow (не curl — вихідний
egress з цієї сесії заблокований проксі на `osbbcopilot.app.n8n.cloud`,
тест зроблено через n8n execution API):
- Execution `5512`, запит без `initData` → `WR-Render: Validate InitData`
  повернув `{"valid":false,"reason":"no_init_data"}` →
  `lastNodeExecuted: "Respond Weekly Render Unauthorized"`. Дані НЕ
  віддані.
- Execution `5513`, запит з коректно підписаним `initData` (HMAC за тим
  самим алгоритмом, що в коді ноди) → `{"valid":true,"hashValid":true,
  "fresh":true}` → дійшло до `Fetch All Project Metrics` →
  `Respond Weekly Render Data` з повними даними по всіх 10 проєктах.

Обидва тести пройдені.

## 3. Google Sheets credential, Postgres credential

Використовуються через n8n credential-посилання (id `ijBsXae1VQfiWISu`,
`9RgEysuE2hzWIIQq`) — самі секрети НЕ потрапляють в JSON-export, тільки
id/назва credential. Це безпечно для git.

## 4. Anthropic API

Викликається через `predefinedCredentialType` (credential id
`U5Ts0Bmqulc3foVf`) — так само безпечно, ключ не в JSON.

## 5. 🔴 Supabase RLS вимкнений на ключових таблицях Archi (нова знахідка, 26.09.2026)

> **Рішення власника 03.11.2026 (`CLAUDE.md` п. 28, OD-4): RLS не вмикати зараз; повернутись до рішення при заведенні першого платного клієнта.** До того публічний ключ Supabase дає повний доступ до цих таблиць; ізоляцію клієнтів тримає лише фільтр `company_id` у запитах n8n.

**Факт, перевірено `list_tables` на проекті `bxawceksdkqlbkdgjvyz`:** Row
Level Security ВИМКНЕНИЙ на таблицях, які Archi читає й пише щодня:
`project_metrics`, `wr_weekly_snapshots`, `wr_plan_items`,
`archi_bot_mode_state`, `time_log`, `money_log`, `rates`, `meeting_log`
(і ще 18 інших таблиць проекту, не всі стосуються Archi). Це означає:
anon-ключ Supabase (клієнтський, публічний за дизайном Supabase) дає
ПОВНИЙ доступ на читання й запис до цих таблиць будь-кому, хто його
знає — по всіх 10 демо-проектах.

Для порівняння: нові таблиці цієї сесії (`archi_thresholds`,
`payment_schedule`) RLS увімкнений одразу при створенні — отже
проблема стосується тільки таблиць, створених до 25.09.2026.

**Статус: НЕ ВИПРАВЛЕНО.** Умисно — вмикати RLS без підготовлених
policies заблокує весь легітимний доступ теж (n8n-воркфлоу
використовують service-role чи прямий Postgres-конектор, не anon-ключ,
тому мали б не постраждати — але це припущення, не перевірено).
Потрібне явне рішення власника: чи приймати цей ризик так само свідомо,
як ризик з токеном бота (п.1), чи готувати policies зараз.

Ремедіація (НЕ застосовувати без підготовлених policies):

```sql
ALTER TABLE "public"."project_metrics" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."wr_weekly_snapshots" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."wr_plan_items" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."archi_bot_mode_state" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."time_log" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."money_log" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."rates" ENABLE ROW LEVEL SECURITY;
ALTER TABLE "public"."meeting_log" ENABLE ROW LEVEL SECURITY;
```

## 6. 🔴 Нова таблиця `kp_log` (04.10.2026) теж без RLS — той самий клас проблеми, не окрема

**Факт:** таблиця `kp_log` (лічильник комерційних пропозицій, Розділ 9.2
RELEASE_PLAN) створена 04.10.2026 БЕЗ RLS — перевірено прямим SQL
(`pg_class.relrowsecurity = false`). Це повторення проблеми п.5 на новій
таблиці, не нова категорія ризику: будь-хто з anon-ключем Supabase може
читати й писати в `kp_log`.

**Статус: НЕ ВИПРАВЛЕНО.** Умисно, з тієї ж причини, що й п.5 — чекає
того самого рішення власника про RLS-policies для Archi в цілому, не
точкового фіксу однієї таблиці.

Ремедіація (НЕ застосовувати без підготовлених policies, те саме
застереження, що й п.5):

```sql
ALTER TABLE "public"."kp_log" ENABLE ROW LEVEL SECURITY;
```

## 7. 🔴 Бот відкритий для будь-якого користувача Telegram (знайдено 09.10.2026, звірено читанням коду `bd4be4da`)

**Факт:** `Telegram Trigger` приймає `message` від будь-кого (`additionalFields: {}`, без `user_ids`/`chat_ids`).
Перевірка відправника (`ALLOWED = ['304884647']`) є лише в `WR: Hard Logic Engine` для команди «кошторис…»
і в трьох `Validate InitData` для Mini App/рендеру/xlsx. Шлях чату `Telegram Trigger → … → Build Request Body →
Call Anthropic → Send Reply` перевірки відправника не має (перевірено обходом графа з'єднань). Отже
будь-хто, хто знайде `@archi_demo_bot`, може: отримати зведення по портфелю з грошима (чат-агент),
вибрати проєкт і писати звіти/імпорт годин і грошей (`WR/Import/Meeting`), писати в `kp_log`, завантажувати
документи (`Doc Intake`).

**Посилюючий фактор:** у `Import: Insert Time Rows` / `Meeting: Insert Rows` поля `Дата`, `Стадія`, `Години`,
`Статус` вставляються в SQL без екранування (екрануються лише `ProjectID`, `Виконавець`, `Завдання`), а
`cleanTimeRows` не перевіряє формат дати/годин. Значення проходять через LLM з тексту користувача.

**Оновлення 27.10.2026 (щодо «посилюючого фактора»):** вузли `Import: Insert Time Rows`, `Import: Insert Money Rows`, `Meeting: Insert Rows` і `WR: Inbox Add` переведено на параметризований SQL (`$1…$n`, `queryReplacement`, явні `::text`/`::date`/`::numeric`; RELEASE_PLAN §116). Значення з тексту користувача більше не вставляються в SQL рядком у цих 4 вузлах. **Оновлення 28.10.2026 (блок A, RELEASE_PLAN §118):** так само параметризовано `WR: Save Weekly Snapshot` і `WR: Save Next Week Plan` — останні вузли, куди йшов вільний текст ПМа (`problems`, `help_needed`, `pm_comment`, `plans_next_week`, `item_text`, JSON блокера). Вільний текст користувача в інтерпольованому SQL: 0 вузлів. **Не виправлено:** 21 вузол Postgres з `'{{ … }}'` у запиті інтерполює лише `chat.id` і `project_id` (регулярки без лапок; шлях запису `project_id` в обхід регулярок не шукали); сам відкритий вхід бота (нижче) не змінювався. Окремо: вихід помилки `WR: Save Weekly Snapshot` (`continueErrorOutput`) нікуди не підключений — збій запису знімка не видно ні в чаті, ні в журналі.

**Рішення власника 03.11.2026 (`CLAUDE.md` п. 30, D5): користувач поза таблицею `user_access` отримує «доступ не надано» і нічого не записує; виконано 03.11.2026 (W1.2): резолвер `user_access` на 4 входах n8n, ролі в `WR: Hard Logic Engine`; у Telegram не прогнано. Нові таблиці `companies`, `user_access`, і `_bak_20261103_*` — з RLS без політик; решта таблиць без RLS (п. 5).**

**Статус: НЕ ВИПРАВЛЕНО. (До рішення власника 03.11.2026 було питання:)** хто має право писати боту (лише власник чи також ПМи;
список Telegram-ID і де він зберігається). Це доступ, не технічний борг для автоматичного фіксу.

## 7б. Нове SQL-вʼю `archi_report_today` (18.10.2026) — без RLS, як і таблиця-джерело

Вʼю `public.archi_report_today` (похідні показники з `project_metrics`) створене 18.10.2026 без обмеження доступу: так само, як
`project_metrics` (див. п. 5, RLS вимкнений). Нових даних воно не відкриває (лише обчислення над тим, що вже читається ключем
сервісу), але додає ще один обʼєкт у тому ж класі ризику. **Статус: НЕ ВИПРАВЛЕНО — частина рішення власника про RLS у цілому** (не вмикати самостійно).

## 8. Нове SQL-вʼю `archi_plan_execution` (18.10.2026) — без RLS

Вʼю `public.archi_plan_execution` (PX-01: підрахунок статусів `wr_plan_items`) створене без обмеження доступу, як і таблиця-джерело (§5, §7). Рішення про RLS — власника; самостійно не вмикати. Нові колонки `wr_plan_items.origin_week`, `carry_count` — без RLS з тієї ж причини.

## 9. Нове SQL-вʼю `archi_snapshot_history` (з 20.10.2026 також `etc_gap_*` і функція `archi_etc_gap_signal`) і функція `archi_snapshot_metrics` (20.10.2026) — без RLS

Вʼю читає `wr_weekly_snapshots`, `project_metrics`, `time_log`, `money_log`, `rates` (усі без RLS, див. §5). Нових таблиць і колонок немає. Рішення про RLS — власника; самостійно не вмикати.

## 10. Нові SQL-функції `archi_snapshot_evm`, `archi_idx_signal`, `archi_ready_gap_signal` і нові колонки вʼю `archi_report_today` / `archi_snapshot_history` (21.10.2026) — без RLS

Нових таблиць немає; джерела (`wr_weekly_snapshots`, `time_log`, `money_log`, `project_metrics`) — без RLS, див. §5. Рішення про RLS — власника. Середовище сесії скасовує міграції з `DROP VIEW/FUNCTION` — такі зміни виконує власник у Supabase SQL Editor.

## 11. Нова таблиця `archi_wr_inbox` (25.10.2026) — RLS увімкнено при створенні

Черга повідомлень ПМа до «Відправити» (текст звіту, розшифровки голосу, опис фото/документів). RLS **увімкнено** одразу (як `payment_schedule`), політик немає: n8n пише ролью `postgres` (власник таблиці, RLS обходить), анонімний ключ API доступу не має. Існуючі таблиці без RLS (§5) не змінювались. Запити n8n підставляли текст ПМа в SQL з екрануванням `'` → `''`; з 27.10.2026 вузол запису в чергу (`WR: Inbox Add`) параметризований (§116). Інші вузли, що працюють з чергою (`WR: Fetch Inbox`, `WR: Inbox Consume`), досі інтерполюють `chat.id` і `project_id` у SQL через `'{{ … }}'`; походження `project_id` (чи може він прийти з вільного тексту) і придатність до ін'єкції не перевірялися — відкрито.


## 12. Звірка з живим станом (аудит документації 29.10.2026) — нове, не виправлено

**Факт (live SQL `pg_class.relrowsecurity`, 29.10.2026):** у схемі `public` 51 таблиця: RLS вимкнено — 28, увімкнено — 23. Порівняно з п. 5 (26.09.2026: 8 таблиць Archi + «ще 18») додались `kp_log` (п. 6) і бекап `_bak_20261018_project_metrics`.

Нові обʼєкти, які п. 7б–11 не перелічують (усі читають таблиці без RLS, нових таблиць немає):
- вʼю `archi_weekly_progress` (29.10.2026, P-10; `sql/2026-10-29_archi_weekly_progress.sql`; у `supabase_migrations` записи немає — застосовано не міграцією);
- функції `archi_acts_plan`, `archi_flow_idx_signal`, `archi_paid_idx_signal`, `archi_vac_signal` (22–24.10.2026);
- вʼю `project_metrics_live` (застаріла) і `rates_coverage_check` (діагностика ставок) — описано 29.10.2026 у `TECH_SPEC` §3; власник `postgres`, n8n їх не читає.

**Демо-дані в робочих таблицях:** `time_log.source='demo_2910'` — 80 рядків / 757 год (вигадані за дозволом власника 29.10.2026); відкат `sql/demo_seed_2026-10-29/rollback.sql` — **перед Ф3 обовʼязково**.

**Персональні дані в публічному репозиторії:** email власника в `docs/RELEASE_PLAN.md` (розділ 64) замасковано 29.10.2026 (рішення власника 5, `CLAUDE.md` п. 14). **У публічній git-історії він лишається** (коміти до 29.10.2026) — так само, як токен (п. 1); переписування історії не виконувалось.

**Статус: НЕ ВИПРАВЛЕНО — частина рішення власника про RLS у цілому** (не вмикати самостійно).

**Кошторис `DEMO_M0.1_Koshtorys` — загальний доступ (виявлено 31.10.2026, `get_file_permissions`):** на файлі є дозвіл `anyone` із роллю `writer` — будь-хто з посиланням може редагувати; додатково `writer` — сервісний акаунт `archi-ai@archi-ai-access.iam.gserviceaccount.com`. Чи потрібен `anyone`, невідомо. **Статус: НЕ ВИПРАВЛЕНО** — рішення власника, самостійно не змінювати.

**Нові таблиці `evm_packages`, `evm_package_done` (01.11.2026, RELEASE_PLAN §143):** створені **з** RLS (`relrowsecurity = true`, політик немає — звичайний ключ не читає, сервісний читає), на відміну від решти таблиць Archi (п. 5). Містять лише демо-дані (`source='demo'`). **Статус: ОК для цих таблиць; рішення про RLS на решті таблиць — як і раніше власника.** Запис у них ведеться через сервісний ключ n8n (Ф3, бот «Видано»); політик на запис не створено свідомо.

**Нові таблиці `koshtorys_sections`, `koshtorys_versions`, `koshtorys_rows`, `koshtorys_changes` (21.11.2026, RELEASE_PLAN §205):** створені з RLS (`relrowsecurity = true`, політик немає — звичайний ключ не читає, сервісна роль n8n працює), бо містять ставки й вартість (`CLAUDE.md` п. 39). Це не зміна рішення OD-4 для наявних таблиць (RLS на них не вмикався). Маскування грошей за роллю при читанні — у SQL-функціях (W1.8), ще не створено.

**Нові таблиці `contract_addenda`, `project_documents`, `koshtorys_comments` (22.11.2026, RELEASE_PLAN §212):** створені з RLS (`relrowsecurity = true`, політик немає), як і `koshtorys_*` (п. 39, 41). Містять посилання на договори, додаткові угоди й коментарі власника. Маскування за роллю — у SQL-функціях, ще не створено. Відомий наслідок п. 28: поки RLS не налаштовано політиками, ізоляцію клієнтів тримає лише фільтр `company_id` у запитах.

**Функції `koshtorys_totals`, `koshtorys_preview`, `koshtorys_approve`, `koshtorys_diff` (22.11.2026, RELEASE_PLAN §213):** `SECURITY INVOKER`, `search_path = public`; виконання відкликано в `PUBLIC`, `anon`, `authenticated` (є лише в ролі сервісу й власника). `koshtorys_approve` пише плани в `project_metrics`; перевірки ролі користувача в ній немає (ролі на паузі, п. 35; RLS вимкнено, п. 28): хто має ключ сервісу чи пряме підключення n8n, може затвердити версію. Параметр `p_approved_by` лише записується. Перевірка ролі «власник» — разом із W1.2.

**Функції `koshtorys_ingest_draft`, `koshtorys_commit_draft` (25.11.2026, RELEASE_PLAN §216):** те саме: `SECURITY INVOKER`, виконання лише `postgres` і `service_role`. `koshtorys_commit_draft` пише графік оплат і план без перевірки ролі користувача (ролі на паузі, п. 35; RLS вимкнено, п. 28); роль «власник» перевіряє лише агент (`ALLOWED_ROLES` у `WR: Hard Logic Engine`). Нові колонки `koshtorys_versions.file_*` містять знімок файлу клієнта (підсумки, графік); таблиця під RLS без політик.

**Функції `evm_classic_indices`, `evm_classic_at` і в'ю `evm_classic_today` (01.11.2026, RELEASE_PLAN §144):** функції `SECURITY INVOKER`, `search_path = public`; в'ю з `security_invoker = true`, тому RLS таблиць `evm_*` діє і через в'ю. Функції читають `project_metrics`, `time_log`, `money_log`, `rates` (без RLS, п. 5) — нових даних не відкривають. Права `EXECUTE` — за замовчуванням (PUBLIC) на функції, що мають лише обчислення; **Перевірено 01.11.2026 (`has_function_privilege`, `has_table_privilege`):** `anon` має `EXECUTE` на обидві функції і `SELECT` на `time_log`, `project_metrics`, `evm_packages` (права таблиці), але `evm_*` закриті RLS без політик, тож пакетів `anon` не бачить; `time_log` і `project_metrics` `anon` і так читає напряму (п. 5). Функції нової дірки не додають. Відкликати `EXECUTE` у `anon` — рішення власника.


**04.11.2026 (W1.5 крок 1):** нова таблиця `company_thresholds` — RLS увімкнено без політик (як `companies`, `user_access`); читає й пише лише n8n (роль postgres) і SQL Editor. Публічний ключ за RLS без політик доступу не повинен мати (запитом з anon-ключем не перевірено).

**05.11.2026 (W5.7 крок 1):** нова таблиця `owner_prefs` — RLS увімкнено без політик (як `companies`, `user_access`, `company_thresholds`); читає й пише лише n8n (роль postgres) і SQL Editor. Публічний ключ за RLS без політик доступу не повинен мати (запитом з anon-ключем не перевірено).

**07.11.2026 (W1.8 крок 1):** нові функції `archi_threshold_req`, `archi_project_signals` — `SECURITY INVOKER`, `search_path = public`; читають `project_metrics`, `wr_weekly_snapshots` та інші таблиці без RLS (п. 5); `EXECUTE` за замовчуванням у PUBLIC (як у інших `archi_*`); нових даних вони не відкривають, але `anon` може викликати їх з довільним `company_id` (ізоляція — як у п. 5, рішення власника OD-4). Відкликати `EXECUTE` — рішення власника.

**Функції `miniapp_evm`, `miniapp_evm_portfolio` (05–06.12.2026, RELEASE_PLAN §262, §264):** `SECURITY INVOKER`, `search_path = public`; `EXECUTE` за замовчуванням у PUBLIC (live SQL `has_function_privilege`, 06.12.2026: `anon`, `authenticated`, `service_role` — так), як у `miniapp_portfolio`, `miniapp_project`, `koshtorys_tab_data`. **Перевірено живим викликом від імені `anon` (транзакція зі скасуванням):** обидві функції повертають `denied / access`, бо `companies` закрита RLS; `evm_packages` для `anon` — 0 рядків; тобто суми EVM через публічний ключ не віддаються. Лишається відомий виняток п. 5: `project_metrics` читається `anon` (18 рядків). Параметр `p_role` передає викликач; маскування грошей для виконавця тримає шлюз, який бере роль із `user_access` (п. 39, 56). Відкликати `EXECUTE` і прив'язати роль до підпису — рішення власника перед першим платним клієнтом (п. 25, 28, 56).

**Функції `miniapp_portfolio`, `miniapp_project`, `koshtorys_tab_data`, `koshtorys_tab_data_exec` — перевірка від імені `anon` (06.12.2026, RELEASE_PLAN §269):** `EXECUTE` у PUBLIC (live SQL `pg_proc`), `SECURITY INVOKER`. Метод: `DO`-блок у `execute_sql`, `set local role anon`, виклик з `p_role='owner'`, у кінці `RAISE EXCEPTION` (транзакція скасована, записів немає). Результат (live SQL): `miniapp_portfolio` — `denied=true` (довжина відповіді 49 символів); `miniapp_project('DEMO-01','owner')` — `ok=true`, 4 553 символи (дані проєкту віддаються без підпису Telegram); `koshtorys_tab_data` — `ok=true`, 59 символів, `koshtorys_tab_data_exec` — `ok=true`, 79 символів (за `koshtorys_versions` 0 видимих рядків для `anon` відповідь, ймовірно, порожня; вміст не розбирався); таблиці: `project_metrics` 18 рядків, `money_log` 160 рядків, `koshtorys_versions` 0 рядків. Висновок: роль `p_role` передає виклик, а не база, тому з публічним ключем Supabase можна викликати `miniapp_project` з `owner`; це наслідок рішення п. 28 (RLS не вмикати до першого платного клієнта) і п. 39; нового рішення тут немає. Повернення — перед першим платним клієнтом (п. 56).
**Функція `miniapp_project_documents` (06.12.2026, RELEASE_PLAN §276):** `SECURITY INVOKER`, `EXECUTE` у PUBLIC. Перевірено від імені `anon` (транзакція скасована): `project_documents` і `contract_addenda` закриті RLS, відповідь порожня (`contract=null`, `count=0`); посилань на договір і ДУ публічний ключ не віддає. Роль `p_role` передає викликач (як у `miniapp_project`) — рішення п. 28, 56.


## 13. Нові таблиці `raci_project_roles`, `raci_matrix` і функції `miniapp_raci`, `miniapp_spent_ready_weeks` (06.12.2026) — без RLS
RLS не вмикався (п. 28). Дані — демо-розстановка RACI (п. 18), грошей немає. Функції створені як `SECURITY INVOKER`; `anon` має право виконання за замовчуванням, як у решти `miniapp_*` (див. п. 12). Наслідок тих самих рішень п. 28 і 56; повернення — перед першим платним клієнтом.
