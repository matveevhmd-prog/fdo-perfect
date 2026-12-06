# W6.2 — JSON-контракт сторінок Mini App (крок 1 плану)

**Статус:** документ, 04.12.2026. Крок 1 `docs/W6_2_IMPLEMENTATION_PLAN.md` §4. Нічого не змінено в живій системі: SQL лише читався (`SELECT`), n8n не чіпано, коду фронтенду немає. Кроки 2 (SQL), 3 (n8n), 4 (фронтенд) — окреме «так» власника через штаб.
**Позначки джерел чисел:** `live SQL` (прочитано 04.12.2026, проєкт `bxawceksdkqlbkdgjvyz`, компанія `DEMO`), `фікстура` (`tests/brief_validate/fixture_demo_2026-12-02.json`, документ брифінгу з живої бази на 02.12.2026), `розрахунок вручну`, `макет` (дошки W6.5, числа демо від 25–31.10.2026, **не** live — правило 20в), `не в SQL` (сьогодні рахує JS в n8n).

## 0. Блок «місце · вплив · борг · масштаб» і тест правила 17

| Пункт | Відповідь |
|---|---|
| Місце в плані | W6.2, крок 1. Вхід для кроку 2 (SQL `miniapp_portfolio`, `miniapp_project`) і кроку 4 (фронтенд). Критичний шлях відео: так, для екранів відео (WD.8–WD.11). |
| Що зачіпає | Лише новий файл + рядки реєстрів документації. Живі функції `archi_brief_doc`, `koshtorys_tab_data`, `koshtorys_tab_data_exec` — контракт береться з них як є. |
| Борг | Закриває ризик «фронтенд вигадує форму JSON». Не створює боргу. Виявлений борг (§10.1): Портфель і Проєкт сьогодні віддає JS у `Build MiniApp Data` (36 КБ коду, формули й кольори в n8n — порушення W1.8, п. 31) — контракт кроку 2 його замінює. |
| Масштаб | N клієнтів: `company_id` і роль визначає шлюз (з `user_access`), не запит. N проєктів: сторінка «Проєкт» — по `project_id`; ємність до 20 проєктів (п. 21). |
| Не перевірено | Поведінка контракту на телефоні; SQL `miniapp_*` ще не існує; ролі `pm`/`operator` у Mini App (дошки лише owner / executor); поточна версія n8n не звірялась. |

**Тест правила 17**
• Технічно: одна схема на сторінку, тон і різницю рахує SQL; фронтенд не порівнює чисел.
• Технологічно: нічого нового; контракт переносимий на будь-який фронтенд (OD-12).
• Методологічно: п. 15 (знак і колір), п. 53 (план зелений, факт нейтральний), п. 39 (гроші), п. 52 (без емодзі), правило 16 (кожне поле має ID).
• Концептуально: сторінки відповідають на «чи доїдемо?» (п. 19, 48); поле `as_of` (F-28) на кожній сторінці (п. 26).

## 1. Загальні правила контракту

### 1.1. Конверт відповіді (шлюз → фронтенд)
```json
{
  "schema": "miniapp/1",
  "page": "portfolio | project | koshtorys | brief | chat | raci",
  "role": "owner | executor",
  "company_id": "uuid",
  "project_id": "DEMO-07 | null",
  "as_of": "2026-12-03",
  "ok": true,
  "data": { }
}
```
• `as_of` = F-28 «Дані оновлено» (`project_metrics.data_updated_at`, для портфеля — максимум по проєктах); фронтенд друкує «Дані оновлено ДД.ММ.РРРР» (п. 26, 53). Сьогодні в `koshtorys_tab_data*` поле зветься `data_updated_at` (timestamptz), у `archi_brief_doc` — `meta.data_date`: шлюз приводить до `as_of`.
• Помилка: `{"ok": false, "denied": true, "reason": "role|access"}` (так уже віддає `koshtorys_tab_data`). Роль `executor` на сторінку «Брифінг» → `denied` (п. 32, 39, 54).
• `company_id` і `role` шлюз бере з `user_access` за підписаним `initData`, не з тіла запиту (план §6.3). У кроці 4 фронтенд їх не надсилає. Формат запиту фронтенд → шлюз: `POST {schema:"miniapp/1", page, project_id?, initData}` (поле `initData` — як читає вебхук `demo-archi-miniapp-api`; уточнено 04.12.2026).

### 1.2. Клітинка показника (`cell`) — для таблиць «План / Факт / Прогноз / Різниця»
```json
{ "plan": 56, "fact": 10, "forecast": 28, "diff": -28,
  "unit": "pcs | hours | uah | pct | pp | index | days",
  "tone": { "plan": "green", "fact": "neutral", "forecast": "red", "diff": "red" } }
```
Правила (усі застосовує SQL, не фронтенд):
| Поле | Тон | Джерело правила |
|---|---|---|
| `plan` | завжди `green` | п. 53 («План завжди пишемо зеленим»), п. 15 |
| `fact` | завжди `neutral` | п. 31, 53 |
| `forecast`, `diff` | за знаком різниці = результат − план: < 0 → `red`; ≥ 0 → `green`; по значенню, округленому як на екрані | п. 15, `FORMULAS` P-08 |
| `null` у значенні | `tone` = `neutral`, фронтенд друкує «—» | п. 9, правило «число не вигадується» |
| ймовірність документації (S-10), дні блокера, неоплата (S-06) | `neutral` (не порівнюються з планом) | п. 15 («Не змінюються»), п. 53 |
Значень `yellow` немає ні в одному полі `tone` (п. 15, п. 53). Емодзі в рядках JSON немає (п. 52). Для індексів з планом 1,00 `diff` = індекс − 1,00 (п. 15).

### 1.3. Маскування грошей для `executor` (п. 39)
• Грошове поле позначене в таблицях нижче колонкою **«executor»**: `маск.` — SQL **не повертає ключ узагалі** (не `null`, не `0`): так робить `koshtorys_tab_data_exec`. `ост.` — поле лишається.
• Грошове = ціна контракту, суми актів і оплат, вартість, собівартість, ставки, субпідряд, прибуток і рентабельність у грошах, P-10 (бюджет приросту, «за гроші власника»).
• Не грошове (лишається): години, терміни, дедлайни, статуси, готовність, індекси без сум (E-05, E-08, P-09), кількості КП і договорів (п. 53), тексти звітів, блокер, «Потрібна допомога».
• Рентабельність у % — **не маскується** (рішення власника 04.12.2026: «те, що у %, завжди показуємо»): `rent_contract`, `rent_cost`, `rent_pct`, `rent_*_pct` лишаються в `executor`. Маскуються лише суми в грошах (прибуток, собівартість, ціна, контракт).
• Ролі `pm` / `operator` у Mini App мають доступ як `owner` до грошей Кошториса (`koshtorys_tab_data` дозволяє `owner|pm|operator`). Дошки макета — лише owner та executor; правило для ПМ у Mini App — відкрите (§10.1, пункт 9).

## 2. Сторінка «Портфель» (`page: portfolio`)
**Джерело (ціль, крок 2):** нова `miniapp_portfolio(company, role)`. **Сьогодні:** таблиця й `pfc` — JS у `Build MiniApp Data` (`data.pfc`, `pfc.diff`, `pfc.fcSig`), частини — `archi_portfolio_cards`, `archi_brief_doc`. Дошки: `Main`, `PortfolioDark`, `PortfolioExec`.

### 2.1. Поля
| Шлях у `data` | Тип | Джерело (ID / SQL) | executor | Правило тону |
|---|---|---|---|---|
| `plan_year.projects` | `cell` (pcs) | P-01; план `plan_year_projects` (`company_thresholds`); факт — проєкти з договором; прогноз — Σ + проєкти з КП | ост. | diff = прогноз − план, п. 15 |
| `plan_year.workload` | `cell` (hours) | P-02; план `plan_year_hours`; факт Σ F-01; прогноз Σ F-06 (п. 10); **АН входять** (п. 53) | ост. | diff = (факт + прогноз) − план |
| `plan_year.done_to_spent` | `cell` (index) | P-09 («Зроблено ÷ витрачено»); АН не входять (п. 53) | ост. | індекс < 1,00 → red; diff = індекс − 1,00 |
| `plan_year.profit` | `cell` (uah) | P-05; план `plan_year_profit`; факт Σ F-25; прогноз Σ F-14; АН входять (п. 53) | **маск.** | п. 15 |
| `plan_year.rent_contract` | `cell` (pct, diff в pp) | P-07 (рентабельність від контракту); АН входять у базу (п. 53) | ост. (відсоток, рішення 04.12.2026) | п. 15 |
| `plan_year.kp_sent` | `cell` (pcs) | P-06 («КП, надіслано»); факт `kp_log`; прогноз — немає (`null`) | ост. (кількості) | diff не рахується, якщо `forecast` = `null` |
| `plan_year.contracts_signed` | `cell` (pcs) | P-06 («Договори, підписано»); прогноз = КП × конверсія | ост. (кількості) | diff = прогноз − план |
| `weekly_progress[]` | масив рядків | P-10, `archi_weekly_progress` (п. 11, 12): `week_start`, `prev_week`, `span_weeks` (> 1 → інтервал «ДД.ММ–ДД.ММ», 06.12.2026), `no_hours_projects[]` (бюджет > 0 при 0 годин), `budget_uah`, `owner_money_uah`, `idx`, `signal` | **маск. весь блок** | `idx` < 1,00 → red; `idx` = `null` → «годин за період не внесено, індекс не рахується» (`note`) |
| `weekly_progress_note` | string | пояснення «09.11 — годин за період не внесено…» і «ДД.ММ — DEMO-09: приріст без списаних годин» (рядки через перенос) | маск. разом із блоком | — |
| `projects_summary` | `{ total, below_plan, in_plan, no_forecast }` | P-11 (кількості); S-03 по проєктах | ост. (кількості); суми — **маск.** | — |
| `projects[]` (згорнутий список) | масив | `id`, `status` (`red|green`), `profit_diff` (P-08/S-03) | `profit_diff` **маск.** | S-03: різниця < 0 → red |
Порядок проєктів у списку — п. 48 (збиток зверху, далі за прострочкою акта E-06, далі за кодом); порядок задає SQL (`order_key`, як у `archi_brief_doc.projects`).
Підпис таблиці «План року», назви рядків і заголовок блоку P-10 — погоджені власником (п. 53); фронтенд бере їх зі словника, не з SQL.

### 2.2. Приклад з live SQL (DEMO, `owner`)
Поля з позначкою у `_src` прочитано live; решта — `null` + `_status` (SQL ще не віддає, §10.1). Це не повна відповідь, а перевірка схеми на справжніх числах.
```json
{
  "schema": "miniapp/1", "page": "portfolio", "role": "owner",
  "company_id": "00000000-0000-4000-8000-000000000001", "as_of": "2026-12-03", "ok": true,
  "data": {
    "plan_year": {
      "projects": { "plan": 56, "fact": null, "forecast": null, "diff": null, "unit": "pcs",
        "tone": {"plan":"green","fact":"neutral","forecast":"neutral","diff":"neutral"},
        "_src": "plan: live SQL archi_threshold('plan_year_projects')", "_status": "fact/forecast не в SQL" },
      "workload": { "plan": 67200, "fact": null, "forecast": null, "diff": null, "unit": "hours",
        "tone": {"plan":"green","fact":"neutral","forecast":"neutral","diff":"neutral"},
        "_src": "plan: live SQL plan_year_hours", "_status": "fact/forecast не в SQL; АН не враховані" },
      "profit": { "plan": 7560000, "fact": null, "forecast": 561787, "diff": -6998213, "unit": "uah",
        "tone": {"plan":"green","fact":"neutral","forecast":"red","diff":"red"},
        "_src": "plan: live SQL plan_year_profit; forecast: live SQL archi_portfolio_cards.hero_values.profit_forecast (561787.41); diff: розрахунок вручну 561787 − 7560000",
        "_status": "forecast без АН (п. 53 — відкрито); fact не в SQL" },
      "rent_contract": { "plan": 20.0, "fact": null, "forecast": null, "diff": null, "unit": "pct",
        "_status": "не в SQL (рахує JS)" }
    },
    "weekly_progress": [
      { "project_id": "DEMO-07", "week_start": "2026-11-30", "budget_uah": 7722, "owner_money_uah": 3823,
        "idx": 0.67, "tone_idx": "red", "_src": "live SQL archi_weekly_progress (один проєкт; рядок портфеля = Σ по проєктах — не в SQL)" }
    ],
    "projects_summary": { "total": 10, "below_plan": 5, "in_plan": 5, "no_forecast": 1,
      "_src": "live SQL archi_portfolio_cards.counts (red 5, green 5), archi_brief_doc.meta.projects_total (10)" }
  }
}
```
Примітка: поточний live `plan_year_profit` = 7 560 000, `plan_year_projects` = 56, `plan_year_hours` = 67 200 (live SQL). Макет має інші числа (прибуток, млн 7,56 збігається; «Договори» 56 збігається; Workload 67 200 збігається) — розбіжностей у планах не виявлено, але факти й прогнози макета (25.11.2026) з live не звірялись (правило 20в).

### 2.3. Варіант `executor` (скорочений приклад)
```json
{ "schema":"miniapp/1","page":"portfolio","role":"executor","as_of":"2026-12-03","ok":true,
  "data": { "plan_year": {
      "projects": {"plan":56,"fact":null,"forecast":null,"diff":null,"unit":"pcs"},
      "workload": {"plan":67200,"fact":null,"forecast":null,"diff":null,"unit":"hours"},
      "done_to_spent": {"plan":1.0,"fact":null,"forecast":null,"diff":null,"unit":"index"},
      "kp_sent": {"plan":null,"fact":null,"forecast":null,"diff":null,"unit":"pcs"},
      "contracts_signed": {"plan":56,"fact":null,"forecast":null,"diff":null,"unit":"pcs"} },
    "projects_summary": {"total":10} } }
```
Ключів `profit`, `weekly_progress`, `projects[].profit_diff` немає (п. 39). Ключ `rent_contract` **є** (відсотки не маскуються, рішення власника 04.12.2026): у приклад вище додається так само, як у §2.2. Приклад — **структура**, значень `null` не вигадано; наповнення — крок 2.

## 3. Сторінка «Проєкт» (`page: project`)
**Джерело (ціль):** нова `miniapp_project(company, project, role)`. **Сьогодні:** `projects[]` у `Build MiniApp Data` (`wr`, `blocker`, `signals`, `*Fmt` рядки з емодзі «🔴 Прогноз відсутній» — п. 52 забороняє). Живі SQL-джерела: `archi_snapshot_history` (E-01…E-08, H-01, H-02), `archi_weekly_progress` (P-10), `archi_acts_plan` (F-18, E-06), `archi_report_today.stage_data` (ETC по стадіях), `archi_project_signals` (S-xx). Дошки: `Project`, `ProjectDark`, `ProjectExec`. Порядок блоків — п. 53 (29.11.2026).

### 3.1. Поля (у порядку блоків на екрані)
| Блок / шлях | Тип | Джерело (ID) | executor | Тон |
|---|---|---|---|---|
| `header.id`, `header.as_of` | string, date | `project_id`, F-28 | ост. | — |
| `header.profit_forecast` (картка «Прогноз прибутку», «до плану») | `{value, to_plan, unit}` | F-14, D-04 | **маск.** | `value` і `to_plan` за знаком, п. 15 |
| `header.money_table[]` — рядки «Прибуток», «Рентабельність», «Собівартість» | масив `cell` | F-14/S-03, F-15 (рентабельність від контракту), F-13/F-02 | «Прибуток», «Собівартість» — **маск.**; «Рентабельність» (%, pp) — ост. (рішення 04.12.2026) | п. 15; план green, факт neutral |
| `header.money_hidden_note` | string | «Гроші приховано для вашої ролі. Години, терміни й готовність доступні.» (є лише в `executor`) | лише executor | — |
| `spent_ready.spent_pct` | number | E-01 (`spent_pct`) | ост. | neutral |
| `spent_ready.ready_pm_pct` | number | E-02 (`ready_pm_pct`) | ост. | neutral |
| `spent_ready.weeks[]` | масив до 12 точок за зростанням `week_start` | ряд графіка «Витрачено й готовність ПМа» (дошка `Project.dc.html`): `week_start`, `spent_pct` = E-01 (години 4 стадій до `week_start + 6` ÷ плановий ETC 4 стадій), `ready_pm_pct` = E-02 (зважена по стадіях знімка); формули як H-01; SQL `miniapp_spent_ready_weeks` (06.12.2026). Для договорів АН — `[]`, фронтенд показує дві смуги | ост. | neutral |
| `etc.plan_hours` | number | F-23 (`etc_plan_hours`) | ост. | `green` (план) |
| `etc.fact_hours` | number | F-03/F-23 (`etc_fact_hours`: лишилось за планом = план − списано) | ост. | neutral |
| `etc.forecast_hours` | number\|null | F-06 (`etc_forecast_hours`, лише якщо всі 4 стадії задані) | ост. | за знаком diff |
| `etc.gap_hours` | number\|null | H-02 (`etc_gap_hours`) і S-04; **у JSON зберігається у знаку екрана: Різниця = ETC_факт − ETC_прогноз** (п. 15; `etc_gap_hours` у SQL має протилежний знак, `FORMULAS` H-02 — перетворення на SQL) | ост. | red якщо < 0 |
| `etc.bars[]` | `[{ "kind":"plan|forecast", "label", "spent", "left", "overrun", "total" }]` | ті самі F-23, F-01, F-06; смуга «За планом» і «За прогнозом ПМа», число в смузі, підпис під нею (п. 53) | ост. | «перевитрата» — red |
| `etc.stages[]` | `[{ "stage":"МБР|ЕП|П|Р", "plan","fact","forecast","diff" }]` (`cell`, hours) + `total` | F-04, F-05, F-23, S-04 (`archi_report_today.stage_data`, `stage_etc_signal`); стадії з планом 0 не показуються | ост. | п. 15 |
| `deadlines.stages[]` | `[{ "stage","plan_date","forecast_date","diff_days","ready_pct" }]` | S-09 (зсув: `diff_days` = план − прогноз), D-10, `wr_deadlines`, `doc_deadlines_plan`, `wr_readiness` | ост. | `diff_days` < 0 → red; `plan_date` green; `ready_pct` neutral |
| `owner_money.weeks[]` («За чиї гроші працювала команда») | `[{ "week_start","budget_uah","owner_money_uah","idx","tone_idx" }]` | P-10 (`archi_weekly_progress`: `budget_uah`, `owner_money_uah`, `idx`, `signal`) | **маск. весь блок** (п. 53: лише власнику) | `idx` < 1,00 → red |
| `acts.acts_to_plan` («Акти ÷ план на дату») | `cell` (index) | E-06 (`acts_plan_idx`); `null`, якщо актів за графіком ще немає | ост.* | < 1,00 → red |
| `acts.paid_to_acts` («Оплата ÷ Акти») | `cell` (index) | E-07 (`paid_to_acts`) | ост. (рішення 04.12.2026) | < 1,00 → red; > 1,00 (аванс) → green |
| `acts.nearest` | `{ "stage","date","probability_of_10" }` | F-18 (`archi_acts_plan`) | ост. | probability — neutral |
| `blocker` | `{ "none":bool, "types":[], "since","days","need" }` | S-11 (`wr_blocker`); «немає» лише зі слів ПМа (п. 9) | ост. | neutral |
| `doc_probability` | `{ "value":0..10 }` | S-10 / F-20 | ост. | neutral, жовтого немає (п. 53) |
| `help_text` | string\|null | S-13 (`wr_help`, текст ПМа) | ост. | — |
| `raci` | `{ "status":"demo", "roles":[], "matrix":[] }` | п. 53; W13 — **не з SQL, демо** | ост. | — |
| `koshtorys_link` | `{ "page":"koshtorys" }` | п. 40, 41 | **маск.** (блок лише власнику; виконавець — «Кошторис» з годинами, §4) | — |
E-06/E-07 — індекси, не суми: виконавцю **показуються** (рішення власника 04.12.2026). Макет `ProjectExec` блок «Акти й оплати» не відображає — дошку `ProjectExec` доповнити в кроці 4. Суми актів і оплат виконавцю не повертаються.

### 3.2. Приклад з live SQL (DEMO-07, `owner`; повертає лише частини, які сьогодні є в SQL)
```json
{
  "schema": "miniapp/1", "page": "project", "role": "owner",
  "company_id": "00000000-0000-4000-8000-000000000001", "project_id": "DEMO-07",
  "as_of": "2026-12-03", "ok": true,
  "data": {
    "spent_ready": { "spent_pct": 78.9, "ready_pm_pct": 54.4,
      "_src": "live SQL archi_snapshot_history (week_start 2026-11-30)" },
    "etc": {
      "plan_hours": 882, "fact_hours": 185.8, "forecast_hours": 605, "gap_hours": -419.2,
      "tone": { "plan": "green", "fact": "neutral", "forecast": "red", "gap": "red" },
      "_src": "live SQL archi_snapshot_history; gap: Різниця = ETC_факт − ETC_прогноз = 185,8 − 605 (розрахунок вручну; у SQL etc_gap_hours = +419,2 з протилежним знаком)"
    },
    "ready_vs_spent_check": { "ready_fc_pct": 53.5, "ready_gap_pp": 0.9, "eff_hours_idx": 0.68, "eff_signal": "red",
      "_src": "live SQL archi_snapshot_history (E-03, E-04, E-05)" },
    "owner_money": { "weeks": [
      { "week_start": "2026-11-30", "budget_uah": 7722, "owner_money_uah": 3823, "idx": 0.67, "tone_idx": "red" },
      { "week_start": "2026-11-23", "budget_uah": 7020, "owner_money_uah": 4525, "idx": 0.61, "tone_idx": "red" } ],
      "_src": "live SQL archi_weekly_progress (останні 2 тижні)" },
    "acts": { "acts_to_plan": { "fact": null, "tone": "neutral" }, "paid_to_acts": { "fact": 1.53, "tone": "green" },
      "_src": "live SQL archi_snapshot_history (acts_plan_idx = null, paid_to_acts = 1.53); acts_to_ev (E-06b) = 0.41 без тону" }
  }
}
```
Звірка: у `fixture_demo_2026-12-02` для DEMO-07 «Бюджет приросту ÷ витрати 0,67», «Готовність +1,1 п.п.», «Години команди 19», «За ваші гроші 3 823 грн» — збігається з live `archi_weekly_progress` (live SQL, 04.12.2026).
Не отримано live SQL (потрібен крок 2): `header.money_table` (F-13/F-14/F-15 по одному проєкту), `etc.stages[]`, `deadlines.stages[]`, `acts.nearest`, `blocker`, `help_text`.

### 3.3. Варіант `executor`
Ключів `header.profit_forecast`, `header.money_table`, `owner_money`, `koshtorys_link` немає; є `header.money_hidden_note`. Усе інше — як у owner (години, терміни, готовність, блокер, допомога, RACI).

## 4. Сторінка «Кошторис» (`page: koshtorys`) — розділ картки проєкту
**Джерело:** `koshtorys_tab_data(p_company, p_project, p_role)` — **готово в SQL**; для `p_role = 'executor'` сама делегує у `koshtorys_tab_data_exec`. Контракт = фактична відповідь функцій (нічого не вигадано). Дошки: `KoshCard`, `KoshCardDark`, `KoshCardExec`. Рішення: п. 40, 41, 46, 53 (29.11.2026: рядок про збиткову стадію й «Дію» не повертати).

### 4.1. Поля (live SQL, DEMO-01)
| Шлях | Тип | Джерело | executor |
|---|---|---|---|
| `ok`, `has_version`, `project_id`, `kind` (`stages|visit`), `version_kind` | bool/string | п. 41 (версії), АН = `visit` | ост. |
| `data_updated_at` | timestamptz | F-28 (→ `as_of`) | ост. |
| `version.{version_no, approved_at}` | number, timestamptz | п. 40 (затверджена версія) | ост. |
| `version.{file_status, file_spreadsheet_id, file_sheet}` | string | п. 41 (посилання на файл) | **маск.** |
| `totals.{contract, cost, cost_team, cost_sub, profit}` | number | п. 8, 41, 46 | **маск.** |
| `totals.{rent_contract_pct, rent_cost_pct}` | number | п. 8, 41 (обидві рентабельності) | ост. (відсотки, рішення 04.12.2026; у `koshtorys_tab_data_exec` сьогодні **немає** — додати в кроці 2) |
| `totals.hours` | number | «Години, план» (п. 53) | ост. |
| `stages[].{stage, hours}` | string, number | п. 46 (години команди) | ост. |
| `stages[].{cost, cost_team, cost_sub, price, profit}` | number\|null | п. 46 | **маск.** |
| `stages[].rent_pct` | number\|null | п. 41 | ост. (відсоток, рішення 04.12.2026; у `exec` сьогодні немає — крок 2) |
| `stages[].rows[].{section, who, hours}` | string, number | п. 46 (рядок: або години команди, або гроші підрядника) | ост. (`is_sub` рядки без `hours`; у `executor` рядків субпідряду **немає**) |
| `stages[].rows[].{cost, is_sub}` | number, bool | п. 46 | **маск.** |
| `visit.{visits, price, hours, rate}` | number | п. 41 (АН: виїзди, ціна виїзду, години, ставка), `kind='visit'` | `price`, `rate` **маск.**; `visits`, `hours` ост. |
| `versions[]` | `{version_no, status, created_at, approved_at, approved_by, file_url, file_sha256, delta}` | п. 41 | `version_no, status, created_at, approved_at` ост.; решта **маск.** |
| `changes[]` («Зміни ТЗ») | `{reason, funding, delta_hours, delta_cost, delta_contract, addendum_id, approved_at}` | п. 40 D-3, п. 41 («Хто платить за зміну») | `delta_hours`, `reason` — **[Припущення]** ост.; `funding`, `delta_cost`, `delta_contract` **маск.** (в `exec` JSON сьогодні `changes` = `[]`: поведінка на непорожніх даних **не перевірена**) |
| `documents.{contract_url, koshtorys_spreadsheet_id, koshtorys_sheet, items[]}` | string, масив | п. 41 («Договір», «Кошторис (файл)») | **маск.** (в `exec` ключа `documents` немає — live SQL) |
| `addenda[]`, `comments[]` | масиви | п. 41 (Додаткові угоди, коментарі-санкції) | **маск.** (в `exec` `addenda` є, але `[]`; на непорожніх даних — не перевірено) |
Тон: у картці Кошториса порівнянь «план/факт» немає, поля `tone` відсутні; кольору на цій сторінці немає, окрім рядків «Хто платить за зміну» (`funding`: `customer` — «Оплачує замовник», `owner_funded` — «За гроші власника», `undetermined` — «Ще не звірено»; назви на екрані за п. 41, у базі англ.).

### 4.2. Приклад `owner` (live SQL, DEMO-01; скорочено — стадії МБР і ЕП, `rows` обрізано)
```json
{ "ok": true, "has_version": true, "project_id": "DEMO-01", "kind": "stages", "version_kind": "initial",
  "version": { "version_no": 1, "approved_at": "2026-11-23T04:55:41.049889+00:00", "file_status": null,
               "file_spreadsheet_id": null, "file_sheet": null },
  "data_updated_at": "2026-12-03T20:06:11.120712+00:00",
  "totals": { "contract": 750000.00, "cost": 548547.86, "cost_team": 348547.86, "cost_sub": 200000.00,
              "profit": 201452.14, "hours": 592, "rent_contract_pct": 26.9, "rent_cost_pct": 36.7 },
  "stages": [
    { "stage": "МБР", "hours": 40.00, "cost": 26170.75, "cost_team": 26170.75, "cost_sub": 0, "price": null, "profit": null, "rent_pct": null,
      "rows": [ { "section": "ГП (Генеральний план)", "who": "Керівник проекту", "is_sub": false, "hours": 24.00, "cost": 15702.45 } ] },
    { "stage": "П", "hours": 180.00, "cost": 184080.36, "cost_team": 94080.36, "cost_sub": 90000.00, "price": null, "profit": null, "rent_pct": null,
      "rows": [ { "section": "Інженерні системи (комплексно)", "who": "Субпідрядник «ІнжПроект»", "is_sub": true, "hours": null, "cost": 90000.00 } ] } ],
  "versions": [ { "version_no": 1, "status": "approved", "approved_at": "2026-11-23T04:55:41.049889+00:00", "file_url": null, "file_sha256": null, "delta": null } ],
  "changes": [], "addenda": [], "comments": [],
  "documents": { "contract_url": "https://drive.google.com/open?id=…", "koshtorys_sheet": "DEMO-01", "koshtorys_spreadsheet_id": "…", "items": [] } }
```
(`…` — id файлу вирізано в документі навмисно.) Підсумки звірено вручну: 26 170,75 + 89 358,89 + 184 080,36 + 248 937,86 = 548 547,86 = `totals.cost` (розрахунок вручну); 750 000 − 548 547,86 = 201 452,14 = `totals.profit`.

### 4.3. Приклад `executor` (live SQL, DEMO-01; повна відповідь `koshtorys_tab_data_exec`, скорочено)
```json
{ "ok": true, "role": "executor", "kind": "stages", "project_id": "DEMO-01", "has_version": true, "visit": null,
  "data_updated_at": "2026-12-03T20:06:11.120712+00:00",
  "version": { "version_no": 1, "approved_at": "2026-11-23T04:55:41.049889+00:00" },
  "totals": { "hours": 592 },
  "stages": [ { "stage": "МБР", "hours": 40.00,
                "rows": [ { "section": "ГП (Генеральний план)", "who": "Керівник проекту", "hours": 24.00 } ] } ],
  "versions": [ { "version_no": 1, "status": "approved", "created_at": "2026-11-23T04:55:41.049889+00:00", "approved_at": "2026-11-23T04:55:41.049889+00:00", "delta": null } ],
  "addenda": [], "changes": [] }
```
Скан ключів (live SQL, читанням): у відповіді `executor` сьогодні немає `cost`, `price`, `profit`, `rent_*`, `documents`, `file_*`, `is_sub`. **Після рішення власника 04.12.2026 `rent_*_pct` і `stages[].rent_pct` мають з'явитися в `executor`** (крок 2: розширити `koshtorys_tab_data_exec`; поточний live-приклад їх ще не містить). Рядок субпідрядника з відповіді виключено повністю (в `П` лишилось 2 рядки команди; сума годин 180 збігається).

## 5. Сторінка «Брифінг» (`page: brief`) — лише `owner`
**Контракт = JSON функції `archi_brief_doc(p_company, p_asof)` без змін** (завдання штабу; опис — `docs/W15_4_BRIEF_DOC_DESIGN.md`, фікстура `tests/brief_validate/fixture_demo_2026-12-02.json`). Верхній рівень (live SQL 04.12.2026): `meta`, `counts`, `sections`, `group_actions`.

| Шлях | Тип | Джерело / ID | Тон |
|---|---|---|---|
| `meta.{as_of, data_date, doc_hash, doc_version, company_id, projects_total, last_pm_report, visible_lines_max, report_dates}` | об'єкт | F-28 (`data_date` → `as_of` конверта), п. 26 | — |
| `counts.{flags, groups, status}` | кількості | P-11, S-03 | — |
| `sections[id=portfolio].rows[]` | рядки з `ref`, `label`, `plan`, `forecast`, `diff` (або `*_pct`, `diff_pp`) і `color` / `color_plan` / `color_target` | P-05, P-11, P-07, P-04 (обидві рентабельності, п. 8) | поле `color` ∈ `red|green` → `tone` |
| `sections[id=portfolio].rows[].no_forecast[]` | `project_id[]` | S-01 | — |
| `sections[id=rework]` | `{ ref:"RW-01", zero, items[] }`; `items`: `project_id, stage, ready_before, ready_now, first_100_week, return_week, hours_after, cost_uah, payer (customer|owner_funded|undetermined), rate_basis` | RW-01, п. 45, 48, 41 | при `zero = true` фронтенд показує нулі (п. 54: «Rework показується завжди») |
| `sections[id=projects].items[]` | `project_id, group (deviation|in_plan|no_forecast), color, flags[], profit_diff, order_key, refs[]` | S-03/P-08, E-06, S-01; порядок п. 48 | `color` → `tone` |
| `sections[id=actions].items[]` | `rank, project_id, situation, primary_kind, headline, marker, insight[], impact[], action{type, purpose, to_role, proposal, template_text, slot{id, max_len, allowed_numbers}}, see_rework, refs[]` | п. 32, 45, 54; Insight → Impact → Action | `marker` і `insight/impact[].color` → `tone` |
| `sections[id=actions].tail.{waiting[], other[]}` | `{project_id, week_start, quote}[]` | Н-2, `RELEASE_PLAN` §247 (live SQL 04.12.2026: `waiting` = 1, `other` = 0). **Показ: один згорнутий рядок під «Планом дій на день»** (рішення власника 04.12.2026); розгортається у список; порожні `waiting` і `other` — рядка немає | — |
| `group_actions[]` | масив | W15.4 (порожній у live) | — |

Правила відображення (фронтенд лише малює):
• `color` (`red|green`) у `archi_brief_doc` → `tone` у фронтенді 1:1; відсутній `color` → `neutral`; значення `yellow` із SQL **не очікується** (п. 15).
• Типи дій `action.type`: `propose` → підпис «пропозиція», `command` → «доручення», `call` → «дзвінок» (п. 54, 29.11.2026).
• Емодзі у `template_text` немає (фікстура) — п. 52; перевірку на емодзі додати до валідатора в кроці 2/3 (не вигадую: пропозиція, §10.1).
• Текст дії: у `archi_brief_doc` лежить `template_text` і слот `slot` для LLM; **готовий текст після ревізора/валідатора** (W15.8/W15.9, п. 55) у цій функції не зберігається — Mini App показує або `template_text`, або фінальний текст з шлюзу; рішення — §10.1, пункт 7.
• `executor` → `denied` (п. 32, 39, 54; панель виконавця без «Брифінгу»).
• Приклад — це фікстура з живої бази (`tests/brief_validate/fixture_demo_2026-12-02.json`) і live-перевірка структури 04.12.2026; тут не дублюється (≈15 КБ, стоп-тригер «б»).

## 6. Сторінка «Чат» (`page: chat`)
**Статус:** SQL-функції для Чату **немає**. Чат сьогодні — потік n8n (`Build Request Body`, детектор Q1–Q10, Anthropic, Sanitize Reply) у боті; рішення «чат у Mini App — виклик вебхука чату чи відправка в бот» відкрите (план §5, §6.2). Нижче — **чернетка контракту**, спирається лише на погоджене (п. 53, 54; дошки `Chat`, `ChatExec`).

| Шлях | Тип | Джерело | executor |
|---|---|---|---|
| `data.as_of` | date | F-28 | ост. |
| `data.example` (приклад діалогу: `question`, `as_of`, `insight[]`, `impact[]`, `action`) | об'єкт | формат Insight / Impact / Дія (п. 53); числа — з SQL, перевіряє код (п. 32) | ост. |
| `data.questions[]` | `{ "n": 1..10, "text" }` | Q1–Q10 LOCKED (`OWNER_MORNING_TEST.md` Частина Б, `TECH_SPEC` §Кнопки) — незмінні номери | Q4, Q5, Q7 — **маск.** (прибрати з масиву) |
| `data.input` | `{ "text": true, "attach_screen": true, "voice": true }` | п. 53 (скріпка, мікрофон) | ост. |
[Рішення 04.12.2026: питання надсилаються в бот; `chat.ask` у Mini App не потрібен до вузла W15.] Відповідь на питання — окремий виклик (`POST page=chat.ask {text | n}`), повертав би `{ question, as_of, insight[], impact[], action, tone? }` у форматі Insight / Impact / Дія. Поле `tone` — лише для рядків із порівнянням з планом (п. 15). Контракт `chat.ask` **не фіксується**, поки не вирішено §10.1, пункт 6.
Приклад не наводиться: live SQL для чату немає (правило «число не вигадується»). Приклад з макета (Q6: «3 240 год», «67 200», «−58 724 год», дата 25.11.2026) — `макет`, не live.

## 7. RACI (`page: raci`, розділ картки проєкту)
Демо-розстановка (п. 18, 53; W13 не реалізовано). Дані — в Supabase (`raci_project_roles`, `raci_matrix`, `source='demo'`; міграція 06.12.2026), функція `miniapp_raci(company, project)`; шлюз повертає її в `data.raci`, картка проєкту — у `data.raci` теж. Контракт: `{ "status":"demo", "version_date":"2026-11-28", "roles":[ "Архітектор 1", …, "Представники замовника" ], "matrix":[ { "activity", "A":[…], "R":[…], "C":[…], "I":[…] } ] }`. Ролі видимості — усі (макет `RaciExec` є; перевірка ролей — беклог до першого платного клієнта, п. 56).

## 8. Weekly Render
**Не входить у цей контракт.** Спека `docs/WEEKLY_REPORT_FORM.md` §2 чинна лише для існуючого вигляду; вузол **W6.6** (нове оформлення; окрема SQL `miniapp_weekly_render(company, role)`, без грошей за п. 7) ще не має дизайн-макета й змін §2 (`ROADMAP` W6.6: ⬜). Контракт — «після W6.6» (п. 3).

## 9. Аудит елементів (правило 18)
Статус: **є** = ID чи пункт CLAUDE.md знайдено й показник живий у SQL; **не в SQL** = показник є в документації, але SQL його не віддає; **пропозиція** = немає джерела — потребує рішення власника.

| Елемент | ID / пункт | Статус |
|---|---|---|
| Конверт: `as_of` «Дані оновлено» | F-28; п. 26, 53 | є (`data_updated_at`, `meta.data_date`) |
| Конверт: `role`, `denied` | п. 39; `koshtorys_tab_data` | є |
| Портфель: рядок «Проєкти» | P-01; п. 53 | не в SQL (JS) |
| Портфель: Workload | P-02; п. 10, 53 | не в SQL; АН не враховані |
| Портфель: «Зроблено ÷ витрачено» | P-09 | не в SQL |
| Портфель: Прибуток | P-05; п. 53 | частково: прогноз у `archi_portfolio_cards.hero_values`, без АН |
| Портфель: Рентабельність від контракту | P-07; п. 8, 53 | не в SQL (JS); брифінг `portfolio` має P-07 і P-04 |
| Портфель: «КП, надіслано» | P-06 | не в SQL (JS, `kp_log`) |
| Портфель: «Договори, підписано» | P-06; п. 53 | не в SQL |
| Портфель: колонка «Різниця», `tone` | P-08; п. 15 | не в SQL (`dSig`, `ppSig` у JS) |
| Портфель: «За чиї гроші працювала команда» | P-10; п. 11, 12 | є по проєкту (`archi_weekly_progress`); рядок портфеля — не в SQL |
| Портфель: список «Проєкти» (згорнутий, `5 нижче плану`) | P-11, S-03; п. 48, 52 | є (`archi_brief_doc.counts`, `projects`) |
| Проєкт: «Витрачено» / «Готовність ПМа» | E-01, E-02 | є (`archi_snapshot_history`) |
| Проєкт: ETC, дві смуги | F-23, F-06, H-02, S-04; п. 53 | є (`archi_snapshot_history`) |
| Проєкт: «По стадіях, год» | F-04, F-05, S-04 | є (`archi_report_today.stage_data`) |
| Проєкт: «Терміни й готовність» | S-09, E-02; D-10 | є (поля `wr_deadlines`, `doc_deadlines_plan`) |
| Проєкт: P-10 по тижнях | P-10; п. 11, 12, 53 | є |
| Проєкт: «Акти ÷ план на дату», «Оплата ÷ Акти» | E-06, E-07 | є (`acts_plan_idx`, `paid_to_acts`) |
| Проєкт: найближчий акт, ймовірність | F-18, F-20 | є (`archi_acts_plan`) |
| Проєкт: Блокер | S-11; п. 9 | є (`wr_blocker`) |
| Проєкт: ймовірність документації | S-10; п. 53 (нейтрально) | є |
| Проєкт: «Потрібна допомога» | S-13 | є (`wr_help`) |
| Проєкт: рядки «Прибуток», «Рентабельність», «Собівартість» | F-14/S-03, F-15, F-13/F-02; п. 15 | не в SQL по проєкту (JS) |
| Проєкт: рядок «Дія» («Нарада 1×1 з ПМ…») у картці макета | п. 32, 54 (дії — у брифінгу) | **прибрати з картки Проєкту** (рішення власника 04.12.2026); у контракті поля немає, дошки `Project`, `ProjectDark` — прибрати рядок у кроці 4 |
| Проєкт: RACI | п. 53; W13 | демо-розстановка |
| Кошторис: підсумки, стадії, версії, зміни, документи | п. 40, 41, 46, 53; `RELEASE_PLAN` §232 | є (`koshtorys_tab_data`) |
| Кошторис: гілка виконавця | п. 39, 46; `koshtorys_tab_data_exec` | є |
| Кошторис: `stages[].price`, `profit`, `rent_pct` | п. 41 (стадійна ціна з `file_totals.stage_money`) | є в схемі, у live DEMO-01 = `null` (файл Кошториса не імпортовано) |
| Брифінг: Стан портфеля / Rework / Усі проєкти / План дій | п. 32, 45, 48, 49, 54; P-11, RW-01 | є (`archi_brief_doc`) |
| Брифінг: `action.type` підписи | п. 54 | є |
| Брифінг: `tail.waiting`, `tail.other` | Н-2, `RELEASE_PLAN` §247 | є; показ — один згорнутий рядок (рішення 04.12.2026); дошку `Brief` доповнити в кроці 4 |
| Чат: Q1–Q10 | п. 36, 53; `OWNER_MORNING_TEST` | є (тексти), SQL-функції немає |
| Чат: приховати Q4, Q5, Q7 для виконавця | п. 53, 54 | є (рішення), логіка — у шлюзі/SQL |
| Чат: поле вводу (скріпка, мікрофон) | п. 53 | є (рішення); канал — відкрито |
| Нижня панель 4 / 3 пункти | п. 53, 54 | є |
| Тон `yellow` | п. 15, 53 | **заборонено** — у контракті немає |
| Емодзі у значеннях | п. 52 | **заборонено**; у поточному JS-шарі є (`'🔴 Прогноз відсутній'`) → прибрати в кроці 2 |
| Активний пункт панелі кольором `--red` | — | пропозиція (не погоджено, `W6_5_MINIAPP_DESIGN_FINAL` §3) — не поле контракту |
| Weekly Render | п. 3, 7; W6.6 | після W6.6 |

## 10. Відкриті пункти для кроку 2 і питання власнику

### 10.1. Чого SQL ще не віддає (список для кроку 2, без вигадування)
1. **Портфель:** функції немає. Рядки P-01, P-02, P-09, P-05 (факт), P-07, P-06 і `diff`/`tone` рахує JS у n8n (`dSig`, `idxSig`, `ppSig`) — порушення W1.8 (п. 31). Крок 2: `miniapp_portfolio`.
2. **АН у P-02, P-05, P-07 (п. 53):** `archi_portfolio_cards.hero_values.profit_forecast` (561 787 грн, live SQL) — без АН; три АН (`DEMO-04-АН`, `DEMO-05-АН`, `DEMO-08-АН`) у `project_metrics` є. Чи входять вони в Σ F-14 у новій функції — реалізувати за п. 53, звірити з Owner View (md5/порівняння, план §4 крок 2).
3. **Проєкт:** функції немає; рядки грошей (F-13/F-14/F-15) по проєкту, ETC по стадіях, дедлайни — зараз у JS. Знак `etc.gap_hours`: SQL (`etc_gap_hours`) віддає протилежний знак до екрана (п. 15) — зафіксувати перетворення в SQL.
4. **P-10 на рівні портфеля** (рядок «Σ по проєктах по тижнях»): `archi_weekly_progress` віддає лише по проєктах; агрегація — брутто (п. 11), у SQL немає.
5. **Кошторис:** у DEMO-01 `stages[].price/profit/rent_pct` = `null`, `version.file_*` = `null`, `documents.items` = `[]` — файл Кошториса не імпортовано (дані, не контракт).
6. **Чат:** SQL-функції і контракту `chat.ask` немає (див. §6).
7. **Брифінг:** `action.template_text` — шаблон; фінальний текст після ревізора (W15.8/W15.9) у JSON не зберігається. Перевірки на емодзі й тон у валідаторі немає в цьому контракті.
8. **Виконавець:** SQL-гілки `executor` для Портфеля і Проєкту немає (є лише для Кошториса). Для Чату — приховування Q4/Q5/Q7.
9. **Роль `pm`:** `koshtorys_tab_data` дозволяє `owner|pm|operator`; Mini App-дошки лише owner/executor; у `user_access` лише `operator` (план §6.1) — вхід виконавця недосяжний до W1.2 (пауза п. 35); варіант виконавця перевіряється SQL-викликом із роллю.

### 10.2. Рішення власника 04.12.2026 (відповіді на п. 1–5 попереднього блоку питань; джерело — повідомлення власника в цій сесії, переказ)
1. **Рентабельність у % виконавцю — показується завжди.** Не маскуються `rent_contract`, `rent_cost`, `rent_pct`, `rent_*_pct`; маскуються суми в грошах. Наслідок: у `koshtorys_tab_data_exec` додати відсотки (крок 2); дошки `ProjectExec`, `PortfolioExec`, `KoshCardExec` доповнити рядком рентабельності (крок 4).
2. **Індекси «Акти ÷ план на дату» і «Оплата ÷ Акти» виконавцю показуються.** Суми актів і оплат — ні.
3. **Рядок «Дія» з картки Проєкту прибрати.** Дії лишаються в брифінгу (п. 32, 54).
4. **`tail` брифінгу — один згорнутий рядок** під планом дій.
5. **Чат: «роби як радиш».** Питання Q1–Q10 надсилаються в бот; у Mini App — закріплений список і приклад відповіді, без виклику вебхука чату на кожне питання (правило 14). Відповідь Insight / Impact / Дія в Mini App — після окремого вузла W15; контракт `chat.ask` не фіксується.
Усі п. 1–5 поки лише в цьому документі й `RELEASE_PLAN` §248; в `DECISIONS_REGISTER` їх вносить штаб (файл поза межами вузла W6.2).


## 11. Сторінка «EVM (класичний)» (`page: evm`) — W7.4, 05.12.2026
**Статус:** контракт і SQL-файл `sql/2026-12-05_w7_4_miniapp_evm.sql` застосовано в живій базі 05.12.2026 (за «так» власника); шлюз (`252050d6`, 06.12.2026) і фронтенд (`miniapp/js/pages/evm.js`) сторінку `evm` віддають; макет погоджено власником (06.12.2026: макет = ТЗ). Гілка окрема від Archi (п. 8, 13, 14): лише класичні назви, без кольору (D8, `EVM_CLASSIC_DESIGN`), без суфіксів і назв Archi.
**Джерело:** `miniapp_evm(company, project, role, asof)` поверх `evm_classic_at` (K-01…K-12, `FORMULAS` §9). Статусна дата D7 — остання завершена неділя перед `asof` (Europe/Kyiv; рішення власника 05.12.2026), одна для PV, EV, AC; підпис «станом на» = `data.as_of_status`. Поле `as_of` конверта — «Дані оновлено» (F-28, `project_metrics.data_updated_at`), як у §1.1, не статусна дата.
| Шлях у `data` | Тип | Джерело | executor |
|---|---|---|---|
| `has_baseline` | bool | наявність пакетів (D9) | ост. |
| `note` | string | лише коли `has_baseline=false`: «Базовий план не заданий»; ключів показників **немає** | ост. |
| `as_of_status` | date | D7 | ост. |
| `baseline_no`, `packages`, `source` (`demo`/`koshtorys`) | число / число / рядок | `evm_packages` | ост. |
| `unit` | `uah` | D4 | ост. |
| `values.bac, pv, ev, ac, cv, sv, eac, etc, vac` | число (грн, 0 знаків) | K-01…K-06, K-09…K-11 | **маск.** (ключ не повертається, п. 39) — рішення власника 05.12.2026 («Так») |
| `values.cpi, spi, tcpi` | число (3 знаки) | K-07, K-08, K-12 | ост. — рішення власника 05.12.2026 |
| `notes[]` | `{k, text}` | «бюджет вичерпано» (K-12, TCPI NULL); «жодного пакета не видано» (EV = 0) | ост. |
Правила: показник без даних — `null` лише всередині `values` при `has_baseline=true` (напр. `eac` при EV = 0); `0` замість відсутності плану заборонено (V5). Ключа `tone` немає; жовтого немає. Договір АН → `denied/not_applicable` (п. 16). Інші помилки — як §1.1 (`role`, `access`, `not_found`).

## 12. Сторінка «EVM (класичний)», портфель (`page: evm_portfolio`) — W7.4 / W6.6, 06.12.2026
**Статус:** SQL `miniapp_evm_portfolio(company, role, asof)` застосовано 06.12.2026 (`sql/2026-12-06_w7_4_miniapp_evm_portfolio.sql`); шлюз (`252050d6`, 06.12.2026) і фронтенд (`#/evm`) сторінку віддають. Макет погоджено власником 05.12.2026. Формули — `FORMULAS` K-13…K-15. Конверт — §1.1: `as_of` = «Дані оновлено» (F-28), `data.as_of_status` = остання завершена неділя (п. 34).
| Шлях у `data` | Тип | Джерело | executor |
|---|---|---|---|
| `has_baseline` | bool | є хоч один проєкт з базовим планом; інакше лише `note` «Базовий план не заданий», `projects_total`, `projects_counted = 0` | ост. |
| `projects_total`, `projects_counted` | числа | проєкти зі стадіями; врахованих (з планом) — підпис «враховано N з M» | ост. |
| `values.cpi, spi, tcpi` | число (3 знаки) | K-14 | ост. |
| `values.bac, pv, ev, ac, cv, sv, eac, etc, vac` | число (грн, 0 знаків) | K-13, K-15; `eac`, `etc`, `vac` = `null`, якщо в хоч одного врахованого проєкту EAC не визначено | **маск.** (ключ не повертається) |
| `projects[]` | масив | `id`, `has_baseline`, `cpi`, `spi`; для ролей із грошима ще `vac` (K-11); порядок: з планом за CPI від меншого, далі без плану за кодом | `vac` **маск.** |
| `notes[]` | `{k, text}` | `eac` — «EAC не визначено: у частини проєктів жодного пакета не видано»; `tcpi` — «бюджет вичерпано» | ост. |
Ключа `tone` немає; жовтого немає (п. 8, 14, D8). Помилки — §1.1 (`role`, `access`). Договори АН не входять (п. 16).


## Доповнення 06.12.2026 (Вик-3.11, власник: «команда, підрядники»)
- `header.money_table[]` (лише ролі з грошима) містить ще два рядки після `cost`: `row:'team'` («Команда») і `row:'sub'` («Підрядники»); комірка як у `cost` (`plan`, `fact`, `forecast`, `diff`, `unit:'uah'`, `tone`); `plan` = D-05, `fact` = F-02 по частині, `forecast` = F-13 по частині (F-11, F-12), `diff` = план − прогноз; для проєкту без прогнозу `forecast` і `diff` = `null`. SQL `miniapp_cost_split`.
- Комірки з `unit:'pct'` (Рентабельність): фронтенд показує значення з одним знаком після коми, `diff` — у «п.п.».
- Проєкт без прогнозу в `projects[]` має `status:'red'` за S-01 («Прогноз відсутній — завжди 🔴», рішення 10.10.2026); це не дефект.
- `data.documents` (лише ролі з грошима; **змінено 06.12.2026, Вик-4.1, п. 41, 53, 57**; замінює `{ contract_url, addenda_url }`): `{ contract, addenda }`. `contract` = `{ title, url, signed_date, status }` або `null` (джерело: `project_documents` `doc_type='contract'`, запасне — `project_metrics.contract_file_url`). `addenda` = `{ count, items[] }`, елемент `{ id, number, agreement_date, description, status, url }`; `status` ∈ `preparing | sent_for_signature | signed | rejected`; `url` = `contract_addenda.file_url`, інакше `project_documents.url` цієї ДУ, інакше `null`. Картка проєкту під «Кошторис проєкту» показує «Договір» і «Додаткові угоди, N»; немає посилання або даних — «не додано». Рядок «Контракт» не повертається (п. 53). Функція `miniapp_project_documents` (`sql/2026-12-06_w2_project_docs_rows.sql`); виконавцю ключа `documents` немає (маска, п. 39; режим лише owner, п. 60).
