# ARCHI — перехідний промпт v5
## Дата: 02.11.2026 | Версія: v5 (замінює v4 від 29.10 і перехідний промпт EVM від 31.10; розділи 2–8, 10–15 v3 — `TRANSITION_PROMPT_2026-10-25.md` — лишаються довідковими до `TECH_SPEC` v3.1)

> **Як читати.** `CLAUDE.md` → `docs/DECISIONS_REGISTER.md` → `docs/ROADMAP_TO_RELEASE.md` → цей файл → `docs/RELEASE_PLAN.md` з кінця. Позначки: **Факт** (перевірено), **[Припущення]**, **Потребує перевірки**. Індекс усіх документів — `docs/README.md`. Перед комітом документації: `python3 scripts/check_docs.py`.

## 1. Живий стан (02.11.2026)

> **Оновлення 06.12.2026:** шлюз Mini App `JvJkgUArCzHO9pY4` — `activeVersionId 252050d6-ed42-4bd7-ab2e-8ab9375c4a04` (містить сторінку `raci` з версії 4ec87904 і evm з W6.4); Supabase: таблиці `raci_*`, `miniapp_project` оновлено (RELEASE_PLAN §272–§274). Core `CKwCsGIwyw9feCY5` не змінювався.
>
> **Оновлення 06.12.2026 (Вик-4.1):** Supabase: функція `miniapp_project_documents`, `miniapp_project` повертає `documents.{contract, addenda}` (RELEASE_PLAN §276); демо-документи DEMO-01…10 (10 договорів, 5 ДУ). Шлюз і core без змін.

**Доповнення 17 05.12.2026 (`RELEASE_PLAN` §268):** core `CKwCsGIwyw9feCY5` — `activeVersionId e779e43b-3c7a-4d0d-acdd-627cda2616e1` (відкат `2c269e07-e5f8-447b-a314-7b8cefc9ad08`, раніше `9d5c163d-3399-4d6f-92f5-340205cf6b55`), 202 вузли; Morning Brief `J3Oqcaa2YBEsVSng` — `3e5d061f-d397-4f41-9253-f066da9461dd` (відкат `bd06b70c-47aa-42d9-97c3-a92d02f71294`, `Array.isArray`); нові `Is Q1 Brief?`, `Render Q1 Brief`, `Send Q1 Brief`; чат Q1 читає `archi_brief_doc`.

**Доповнення 17 06.12.2026 (`RELEASE_PLAN` §262–§264):** Supabase `bxawceksdkqlbkdgjvyz` — нові функції `miniapp_evm`, `miniapp_evm_portfolio` (EVM класичний, проєкт і портфель; відкат `sql/2026-12-05_w7_4_miniapp_evm_rollback.sql`, `sql/2026-12-06_w7_4_miniapp_evm_portfolio_rollback.sql`); в'ю `evm_classic_today` — статусна дата «остання завершена неділя»; 54 демо-факти `evm_package_done` DEMO-01…10 (відкат `sql/2026-12-05_w7_4_evm_demo_done_rollback.sql`); n8n не змінювався; шлюз і фронтенд сторінок `evm`, `evm_portfolio` ще немає (W6.6).

**Доповнення 16 05.12.2026 (`RELEASE_PLAN` §258, §259):** Morning Brief `J3Oqcaa2YBEsVSng` — `activeVersionId bd06b70c-47aa-42d9-97c3-a92d02f71294` (відкат `f5897802-10d2-4f10-825c-b4d3c73672c3`, раніше `8d397667-25d5-4cd8-a4c7-dddc6b190939`), 16 вузлів; змінено лише `Validate And Render` і `Build Repair Request` (`retry_prompt`) (валідатор W15.8: критерії 1–13, `validateRender`, до 2 повторів, запасний текст із позначкою; сповіщення оператору — вузол `Alert Operator`); Supabase без змін; перевірено на живому `archi_brief_doc(DEMO)` 05.12.2026 (0 помилок), живе виконання 08:30 не перевірено; дірки — §259.

**Доповнення 11 29.11.2026 (`RELEASE_PLAN` §229):** Supabase — функція `archi_morning_brief(uuid,date)` замінена на v3 (нові ключі `deviations[].rows`, `rework[]`, `portfolio.rework`, `facts.comment`); попередня збережена як `archi_morning_brief_pre_v3`; схема таблиць без змін; n8n без змін.

**Доповнення 10 28.11.2026 (`RELEASE_PLAN` §225, §226):** n8n `ARCHI: Morning Brief` `J3Oqcaa2YBEsVSng` — `activeVersionId c6737c47-00eb-4822-abb8-fba77fda752e` (відкат `9606e98e-a014-4c54-ac8f-8b0808be5059`), 11 вузлів; Supabase — `company_thresholds` DEMO: `plan_year_hours` 67 200, `plan_year_projects` 56, `plan_year_contract` 37 800 000, `plan_year_profit` 7 560 000 (міграція `wd12_capacity_legend`); core без змін. Відкрито: credential `Anthropic account` недійсний (`invalid x-api-key`, виконання 9778).

**Доповнення 15 02.12.2026 (`RELEASE_PLAN` §236):** Morning Brief `activeVersionId 30daf2a7-10a3-47ec-8aa1-31fe0c3871c4` (live 04.12.2026; відкат `3b19f8b6-1a00-492a-ac03-fab2c53e1529`, раніше `55fa9ffd-9c64-475d-90ae-5882e7224065`); Supabase — `archi_morning_brief` v5 (відкат `sql/2026-12-02_archi_morning_brief_v5_rollback.sql`); групи актів і звітів, без 🟡, адресат ПМ (п. 54); Telegram не перевірено.
**Доповнення 14 30.11.2026 (`RELEASE_PLAN` §235):** Morning Brief `activeVersionId 55fa9ffd-9c64-475d-90ae-5882e7224065` (відкат `5ce3435d-e3da-4411-9396-172f8fff0168`); `Add Portfolio Block` без 🟡; перший автоматичний запуск 9787 успішний, 12 вузлів.
**Доповнення 05.12.2026 (`RELEASE_PLAN` §253, останній розділ — шлюз і кнопка):** core `CKwCsGIwyw9feCY5` — `activeVersionId 9d5c163d-3399-4d6f-92f5-340205cf6b55` (змінено лише URL кнопки у вузлі `Send MiniApp Open Button` на новий Mini App; відкат `1e4459ea-caca-4bdf-83f2-e2cd3a8cbaa5`, 199 вузлів); новий workflow шлюзу `DEMO Archi MiniApp API` `JvJkgUArCzHO9pY4` (`a94e74e7-e5bc-47a9-8db1-de484a96ea68`, 6 вузлів); хостинг — Cloudflare Workers `fdo-perfect`.
**Доповнення 13 29.11.2026 (`RELEASE_PLAN` §233):** Morning Brief `activeVersionId 5ce3435d-e3da-4411-9396-172f8fff0168` (відкат `7f0fdeb7-8655-44b7-bf0e-f4c67ebc9ba0`; раніше `fe1f6c7e`, `7be5da7d`); блок Rework, дія Rework, без ліміту 5 дій, кілька повідомлень (`Split Messages`, 12 вузлів); Supabase — `archi_morning_brief` v4 (відкат — зворотне перейменування, `sql/2026-11-29_archi_morning_brief_v4_rollback.sql`); Telegram не перевірено.
**Доповнення 12 29.11.2026 (`RELEASE_PLAN` §231):** Morning Brief `activeVersionId fe1f6c7e-05f3-4b05-b799-fae393f759eb` (відкат `7be5da7d-b963-4153-be89-11c9d33c19f3`); змінено `Add Portfolio Block` (колір за знаком, п. 15) і `Validate And Render` (коментар п. 49); Telegram не перевірено.
**Доповнення 11 28.11.2026 (`RELEASE_PLAN` §228):** n8n `ARCHI: Morning Brief` `J3Oqcaa2YBEsVSng` — `activeVersionId 7be5da7d-b963-4153-be89-11c9d33c19f3` (відкат `c6737c47-00eb-4822-abb8-fba77fda752e`; змінено вузол `Add Portfolio Block`: блок «Усі проєкти», п. 48); Supabase: міграція `morning_brief_deviations_p48` — ключ `deviations[]` у `archi_morning_brief` (відкат `sql/2026-11-28_morning_brief_deviations_rollback.sql`); core `1e4459ea` без змін. Telegram-вигляд не перевірено; credential `Anthropic account` недійсний (§226).

**Доповнення 9 25.11.2026 (`RELEASE_PLAN` §222):** core `CKwCsGIwyw9feCY5` — `activeVersionId 1e4459ea-caca-4bdf-83f2-e2cd3a8cbaa5` (W6.5a нічна тема, 26.11.2026, §223; попередня `e1176fb0-c3f8-499d-82bd-fac02c2a8c98` (відкат `8f4a823f-3fd5-491b-a60c-50116b40cfbf`), 199 вузлів; вкладка «Кошторис» в Owner View; Supabase: функція `koshtorys_tab_data` (міграції `w2_m7`, `w2_m7b`, `w2_m7c`).
**Доповнення 29.11.2026 (`RELEASE_PLAN` §232):** Supabase — функція `koshtorys_tab_data_exec` і гілка `executor` у `koshtorys_tab_data` (міграція `w2_koshtorys_tab_data_executor`); n8n не змінювався (core `1e4459ea`, 199 вузлів).

**Доповнення 8 25.11.2026 (`RELEASE_PLAN` §221):** Supabase — 4 проєкти (22-24, 24-11, 24-37, 24-52) у компанії `ARCHIVE`; у DEMO 14 рядків `project_metrics` (10 зі стадіями + 4 АН); core без змін.

**Доповнення 6 25.11.2026 (`RELEASE_PLAN` §218):** Supabase — функція `archi_morning_brief` змінена (Н-2, Н-3, Н-5); схема таблиць без змін; core `CKwCsGIwyw9feCY5` без змін.
**Доповнення 8 25.11.2026 (`RELEASE_PLAN` §220):** n8n K6sm `K6smBd5xWZLWx9rr` — `activeVersionId af02b90d-fcf2-49df-9599-615375afe4eb` (відкат `1c1264c1-3840-434a-b859-97535eb331dc`), 14 вузлів; перегляд Кошториса показує вартість, собівартість і прибуток по стадіях; core без змін (`8f4a823f`, 197 вузлів).

**Доповнення 7 25.11.2026 (`RELEASE_PLAN` §216, §217, §219):** Supabase: функції Кошториса M5a (нагляд, Н-7), M6 (`koshtorys_ingest_draft`, `koshtorys_commit_draft`, п'ять колонок знімка файлу в `koshtorys_versions`); n8n K6sm `K6smBd5xWZLWx9rr` — `activeVersionId 1c1264c1-3840-434a-b859-97535eb331dc`, 14 вузлів (відкат `23c5765e-0c7b-49fb-9f95-f34893f240f6`); core `CKwCsGIwyw9feCY5` без змін (`8f4a823f`, 197 вузлів).

**Доповнення 5 21.11.2026 (`RELEASE_PLAN` §205):** схема Supabase: додано 4 таблиці `koshtorys_*` (W2.1 / M1, RLS без політик, порожні); core `CKwCsGIwyw9feCY5` без змін — `activeVersionId 8f4a823f-3fd5-491b-a60c-50116b40cfbf`, 197 вузлів. W2 — перший вузол критичного шляху (`CLAUDE.md` п. 40).

**Доповнення 4 20.11.2026 (`RELEASE_PLAN` §204, додаток 3):** core `CKwCsGIwyw9feCY5` — `activeVersionId 8f4a823f-3fd5-491b-a60c-50116b40cfbf`, 197 вузлів (П2h: без дублю Insight, акценти жирним, тези дзвінка; відкат `77dd745b-3589-4ac8-a207-3726ce25a98a`).

**Доповнення 3 20.11.2026 (`RELEASE_PLAN` §204):** core `CKwCsGIwyw9feCY5` — `activeVersionId 77dd745b-3589-4ac8-a207-3726ce25a98a`, 197 вузлів (П2g: `Sanitize Reply` верстає чат-картку кодом за п. 4; відкат `17c47202-2baf-457e-a201-20b4e7236667`).

**Доповнення 2 19.11.2026 (`RELEASE_PLAN` §203):** core `CKwCsGIwyw9feCY5` — `activeVersionId 17c47202-2baf-457e-a201-20b4e7236667`, 197 вузлів (W1.8 крок 3: `Build MiniApp Data` читає кольори й сигнали з SQL; запити метрик Mini App і чату додають `sig`, `cards`; відкат — `730b080f-3a60-4703-adbc-e5f3b613a79c`). Supabase: `archi_portfolio_cards`; демо-дані: баланс 8/3/3.

**Доповнення 19.11.2026 (`RELEASE_PLAN` §202):** core `CKwCsGIwyw9feCY5` — `activeVersionId 730b080f-3a60-4703-adbc-e5f3b613a79c` (П2f.2: діагностика блоку «Висновок»; попередня `3cd872a8-49a4-4a34-be8a-18509fb77e74` (П2f.1: Sanitize без відкидання блоку; попередня `db831301-d3fd-40c2-b49f-035a12c7845c`, 197 вузлів (П2f: B-28, кілька дій по маршрутах, розбиття повідомлень; відкат `a42e90b8`). Supabase: `archi_morning_brief` з `advices`/`events`, `archi_card_facts.routes`. Probe `IjaLbSxFozcL5zj7` — не опублікований.

**Доповнення 17.11.2026 (`RELEASE_PLAN` §200):** core `CKwCsGIwyw9feCY5` — `activeVersionId a42e90b8-3c61-4613-8174-0d77ee720ccd`, 197 вузлів (П2e крок 1: Sonnet, 2400 токенів, розбір обірваного JSON; перед тим `d9496182-7b70-4150-8808-1618a53f4e62`; haiku-5-5 `918ee03b-2f3c-4330-af0e-6938074f1eeb` відкочено: 400 temperature; раніше `34f82ff5-89dd-4c6f-bd8e-8de89a229cba`); Supabase: `archi_card_facts` (route з `archi_morning_brief`); таблиця адресатів — `docs/BRIEF_ADDRESSEE_RULES.md` (B-25, B-26); відкрито: тест власника в Telegram, міграція рушія під таблицю, формат брифінгу, Owner View (паралельна сесія).

**Доповнення 16.11.2026 (`RELEASE_PLAN` §199):** брифінг `J3Oqcaa2YBEsVSng` — `activeVersionId 9606e98e-a014-4c54-ac8f-8b0808be5059`; Supabase: `archi_morning_brief` + `pm_escalation`, `client_unpaid`. Core `CKwCsGIwyw9feCY5` без змін: `34f82ff5`.
**Доповнення 15.11.2026 (`RELEASE_PLAN` §198):** core `CKwCsGIwyw9feCY5` — `activeVersionId 34f82ff5-89dd-4c6f-bd8e-8de89a229cba`, 197 вузлів (П2d: потреба блокера і Impact без прогнозів; відкат `d04ef8a0`).
**Доповнення 15.11.2026 (`RELEASE_PLAN` §197):** core `CKwCsGIwyw9feCY5` — `activeVersionId d04ef8a0-edf0-4fc7-af08-2471d859a310`, 197 вузлів (П2c: короткий JSON-промпт картки чату; відкат `5b0dd3e2`).
**Доповнення 15.11.2026 (`RELEASE_PLAN` §196):** core `CKwCsGIwyw9feCY5` — `activeVersionId 5b0dd3e2-3afe-47f0-adee-05299acc3da1`, 197 вузлів (П2b: картка чату від коду; відкат `c9a11286`).
**Доповнення 13.11.2026 (`RELEASE_PLAN` §195):** core `CKwCsGIwyw9feCY5` — `activeVersionId c9a11286-ba6d-4406-a832-61917a7de21b`, 197 вузлів (B-20: швидкий Щотижневий рендер, `d97dbabe`; B-17: валідатор відповіді чату); відкат `d97dbabe-a47c-43f7-b832-65ee41820ca3`, далі `4a5df71b-ba97-42a8-bbdd-179ce53fdfeb`. Беклог і план: `docs/DEMO_BACKLOG_2026-11-13.md`, `docs/DEMO_FIX_PLAN_2026-11-13.md`.
**Доповнення 11.11.2026 (`RELEASE_PLAN` §190):** core `CKwCsGIwyw9feCY5` — `activeVersionId 4a5df71b-ba97-42a8-bbdd-179ce53fdfeb`, 197 вузлів (V10: onError/повтор/запасні повідомлення, temperature 0.2; відкат `eb57069b-a23e-4879-959f-9c0516c178d9`); Morning Brief `911fa93b-b2df-4af5-89fc-1e7bded18803` (відкат `a3324b54-fd60-4e38-a5b7-60e18f18408d`); новий workflow «ARCHI: LLM Health Check» `Sna7JWxq3BpRDJIs` (щодня 07:30). Рядок core `978db8b8` нижче застарів.

**Доповнення 11.11.2026:** входить у core `4a5df71b`: V5 ( формат чисел Weekly Render і Owner View; V9: 1А 2А 3Б 4Б; відкат `d3fa185e`, до V5 `229f011a`); Supabase — `company_thresholds` для DEMO (план ×0,2, `sql/2026-11-08_v9_demo_plan_scale*.sql`); `CLAUDE.md` п. 36 і потік W12 «Фінансова ліквідність власника» (oneBfinance, касовий розрив, Q4–Q6) — лише зафіксовано на карті (§193), не реалізовано; відкрито: п. 7 V4 (підписи Weekly Render), V3, V6–V8 (акаунт власника).
**Доповнення 07.11.2026:** Morning Brief `J3Oqcaa2YBEsVSng` — формат v2 (Insight → Impact → Action), `activeVersionId a3324b54-fd60-4e38-a5b7-60e18f18408d`, відкат `cb4b50e8-1acd-457c-a37f-16647d00fcb7` (`RELEASE_PLAN` §186); Supabase — міграція `w5_7_brief_action_types`.
**Доповнення 07.11.2026 (п. 35):** пауза W1; пріоритет — демо-відео, `docs/DEMO_VIDEO_PLAN_2026-11-07.md`, старт нової сесії — `docs/START_PROMPT_DEMO.md`.
**Доповнення 07.11.2026:** Supabase — міграція W1.8 крок 1 (`archi_project_signals`, `archi_threshold_req`, `RELEASE_PLAN` §184); n8n без змін.
**Доповнення 05.11.2026:** другий workflow «ARCHI: Morning Brief» `J3Oqcaa2YBEsVSng` (11 вузлів, опублікований, розсилка ввімкнена, W5.7, `RELEASE_PLAN` §174); core `a4c89c3c`, 191 вузол — без змін.
- **n8n core** `CKwCsGIwyw9feCY5`: `activeVersionId eb57069b-a23e-4879-959f-9c0516c178d9`, 193 вузли (V5, 07.11.2026: формат чисел у `Build Weekly Render HTML`; відкат `229f011a-5a3f-4d34-b7bf-a55efbab6af9` = вміст `978db8b8`; DR-14, 05.11.2026: +`Send Thinking Ack`, `Send LLM Fallback`; відкат `a4c89c3c-3892-40d0-91e6-7e9ba5eb49d9`); раніше 191 вузол (колір hero-карток 04.11.2026; перед тим W1 M5 `eab0cf36`, 03.11.2026; відкат до M5 — `eab0cf36`); K6sm `23c5765e`, RC7H `6a8d9dbe`, збігається з `workflows/DEMO_Archi_Agent_Core.json` (звірено 03.11.2026). Остання публікація 03.11.2026 (`RELEASE_PLAN` §160, виправлено `WR: Detect Doc Type`); попередня `bc449cbd` — ID відкату. Sub-workflow K6sm `K6smBd5xWZLWx9rr` — активна `cf904641` (звірено 01.11); у git його немає.
- **Supabase** `bxawceksdkqlbkdgjvyz`: нове з 01.11.2026 — `evm_packages` (100 демо-пакетів), `evm_package_done` (порожня), функції `evm_classic_indices`, `evm_classic_at`, в'ю `evm_classic_today`; `project_metrics` 18 рядків; `wr_weekly_snapshots` 101 рядок (`live SQL`).
- **Репозиторій** `matveevhmd-prog/fdo-perfect`, `main`.

## 2. Карта
| Фінал | Стан |
|---|---|
| Ф1. Демо власникам АБ-компаній | показ 03.11.2026 **скасовано** (`CLAUDE.md` п. 24); демо-дані — сценарний актив |
| Ф2. Реліз | критерії R-1…R-13 — `ROADMAP_TO_RELEASE.md` §2 |
| Ф3. Перші клієнти | потік W1 (багатоклієнтність і безпека) першим; блокують OD-1…OD-6 |

**Наступна сесія — CTO Senior (штаб)** за `docs/START_PROMPT_HQ.md`; пакет передачі — `docs/HANDOVER_CTO.md`. Інші сесії закриваються після результату (`CLAUDE.md` п. 20).

## 3. Що зроблено після v4 (29.10.2026 → 02.11.2026, `RELEASE_PLAN`)
- §133–§139: аудит документації й рішення за ним; Q1/Q8 виправлено.
- §140–§141: правило кольору п. 15 (від'ємне = 🔴) на індекси й виконання плану.
- §142–§144: гілка «EVM (класичний)»: джерело плану — Supabase (п. 17), таблиці, функції, в'ю.
- §145: CTO Checkpoint 01.11.2026 (P0 0 · P1 3 · P2 9).
- §146–§148: живий цикл звітів С1, перебалансування демо-сценаріїв, сценарій 5.
- §149–§155: єдина карта, факти з коду, відповіді власника, реєстр рішень, індекс і перевірка документації.

## 4. Відкрито
- Рішення власника: `ROADMAP_TO_RELEASE.md` розділ 6 (OD-N) та `DECISIONS_REGISTER.md` розділ C (суперечності).
- Борг і знахідки: `CTO_CHECKPOINT_01.11.2026.md`.
- Прогалини документації: `docs/ARCHI_FEATURES_v1.md` («3 фічі: що входить/не входить», запланований у чернетці демо, не створений) — W0.5 карти; `TECH_SPEC` v3.1 — PR фіналізації.

## 5. Уроки сесії 01–02.11.2026 (для профільної інструкції)
1. Перш ніж стверджувати, що чогось «немає в документах», шукати по **всіх** `docs/*.md` і `archive/`, не по вибраних файлах (помилка з `FEATURE_IDEAS.md`).
2. Закрите рішення власника записується в `CLAUDE.md` і `DECISIONS_REGISTER.md` тієї ж відповіді; рішення, розкидані по документах, породжують блукання.
3. Номери (пункти `CLAUDE.md`, розділи `RELEASE_PLAN`) після паралельних злиттів перевіряти: `python3 scripts/check_docs.py`.
4. Рекомендацію давати лише після читання документів і коду; «чого не знаю» перевіряти кодом (власник: «прочитай код»).
5. Архітектурні рішення, які власник бачить як блукання, закривати одним документом-картою, а не серією сесій.

## 6. Інфраструктура
Реєстр — `ARCHI_TECH_SPEC_v3_1.md` §6 та `TRANSITION_PROMPT_2026-10-25.md` §4 (K6sm, RC7H `RC7HNVlJtuPLtvYV`, Sheets Helper `nGcSyWfuMO7vjTn6`, Representative Bot `I3K5tBj0FWF1dbWb` — не чіпати).
