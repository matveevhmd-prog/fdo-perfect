#!/usr/bin/env python3
"""Генератор SQL-пакета WD.13 (оновлення демо-даних до 03.12.2026).

Усі файли пакета беруть сценарні входи з ОДНОГО місця (INPUT_ROWS нижче), щоб
apply, rehearsal і SELECT-перевірка не розходились. Нічого не застосовує до бази.
Запуск: python3 scripts/gen_wd13_sql.py   (перезаписує sql/2026-12-03_wd13_*.sql)
Дизайн: docs/WD13_DEMO_DATA_REFRESH_DESIGN.md; рішення власника 03.12.2026 — у дизайні §10 і доповненні.
"""
import os

COMPANY = "00000000-0000-4000-8000-000000000001"
OUT = os.path.join(os.path.dirname(__file__), "..", "sql")

# --- сценарні входи (по проєкту): П/Р — готовність ПМа на 5 тижнів (02.11, 09.11, 16.11, 23.11, 30.11);
# ЕП — стала; mh — коефіцієнт «фактичні години / планові години приросту» по тижнях; me — коефіцієнт прогнозу ETC;
# ex — додаткові години (переробка); no_r — з якого тижня ПМ не дає ETC по стадії Р (0 = дає завжди).
# Тексти — звіти ПМа (п. 9: числа лише зі слів ПМа; тут тексти без чисел, числа — в полях).
DONE = '[{"status":"done","item_number":1},{"status":"done","item_number":2}]'
PART = '[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]'
INPUT_ROWS = [
    # project, rp, rr, rep, mh, me, ex, no_r, pa, pd, dl, blocker, plans, problems, help, comment, items
    ("DEMO-01", [100]*5, [63, 65, 68, 70, 80], 100, [0.8]*5, 0.8, [0]*5, 0, 9, 8,
     '{"Р":"2026-12-18"}', '{"types":[]}',
     "1) Закрити розділ ОВіК після виходу субпідрядника; 2) Продовжити стадію Р",
     "Невелика затримка погодження з замовником, на терміни не впливає. Субпідрядник по ОВіК не починає роботу, чекає аванс.",
     "не потрібно",
     "Стадія П закрита, акт підписано, стадія Р іде за планом.", DONE),
    ("DEMO-02", [92, 100, 100, 100, 100], [20, 18, 24, 30, 40], 100, [0.8]*5, 0.8, [0]*5, 0, 6, 6,
     '{"Р":"2027-01-15"}', '{"types":[]}',
     "1) Узгодити склад аркушів Р із замовником; 2) Продовжити стадію Р",
     "Проблем немає.", "не потрібно",
     "Стадія П закрита, акт підписано, працюємо по Р.", DONE),
    ("DEMO-03", [69, 71, 72, 74, 75], [17, 18, 20, 22, 24], 100, [1.9]*5, 1.6, [0]*5, 0, 3, 3,
     '{"П":"2026-12-15","Р":"2027-02-26"}', '{"types":[]}',
     "1) Погодити із замовником нове планування; 2) Скласти перелік змін для додаткової угоди",
     "Замовник повторно змінив планування, годин більше, ніж у Кошторисі.",
     "Обговорити із замовником додаткову угоду на зміну планування",
     "Годин іде більше плану, зміна ТЗ зафіксована.", PART),
    ("DEMO-04", [100]*5, [100]*5, 100, [1.0]*5, 0.0, [0]*5, 0, 9, 10,
     '{}', '{"types":[]}',
     "Чекаємо оплати по актах", "Проблем немає.", "не потрібно",
     "Проєкт завершено: усі стадії здано.", DONE),
    ("DEMO-05", [10]*5, [0]*5, 70, [1.0]*5, 1.0, [0]*5, 0, 2, 2,
     '{"ЕП":"2026-11-27","П":"2026-12-02","Р":"2027-02-12"}',
     '{"need":"перевести архітектора з іншого проєкту і профінансувати аванс, або погодити із замовником перенесення дедлайну","since":"2026-09-15","types":["люди","гроші"]}',
     "1) Знайти архітектора; 2) Погодити аванс", "", "Рішення власника: люди та аванс",
     "Роботи на проєкті немає: блокер триває.", "[]"),
    ("DEMO-06", [100, 100, 100, 85, 90], [6, 7, 9, 10, 12], 100, [1.0]*5, 1.0, [0, 0, 0, 36, 26], 0, 5, 5,
     '{"П":"2026-12-18","Р":"2027-01-18"}', '{"types":[]}',
     "1) Закрити зауваження експертизи по П; 2) Продовжити стадію Р",
     "Стадію П повернула експертиза на доопрацювання, готовність П впала зі 100% до 85%.",
     "не потрібно", "Закриваємо зауваження експертизи по П.", PART),
    ("DEMO-07", [66, 68, 70, 72, 74], [10, 11, 12, 13, 14], 100, [2.0]*5, 1.5, [0]*5, 0, 4, 4,
     '{"П":"2026-12-18","Р":"2027-02-12"}', '{"types":[]}',
     "1) Погодити із замовником зміну обсягу; 2) Скласти перелік змін для додаткової угоди",
     "Додаткові узгодження з експлуатуючою організацією збільшили трудомісткість П.",
     "Прошу обговорити із замовником оплату додаткових змін",
     "Годин іде більше плану, фіксую причини.", PART),
    ("DEMO-08", [100]*5, [100]*5, 100, [1.0]*5, 0.0, [0]*5, 0, 10, 10,
     '{}', '{"types":[]}', "Проєкт завершено", "Проєкт завершено: усі стадії здано, акти підписано й оплачено. Проблем немає.",
     "не потрібно", "Усі стадії здано.", DONE),
    ("DEMO-09", [53, 57, 60, 63, 65], [5, 6, 8, 9, 10], 100, [1.1, 1.1, 1.1, 1.1, 0.0], 1.2, [0]*5, 3, 7, 6,
     '{"П":"2026-12-18","Р":"2027-02-12"}', '{"types":[]}',
     "1) Довести готовність П до 70%",
     "", "Потрібне рішення замовника щодо комплектації стадії Р",
     "Залишок по Р оцінити не можу: відповіді нема.", PART),
    ("DEMO-10", [100]*5, [28, 31, 35, 40, 45], 100, [0.8]*5, 0.8, [0]*5, 0, 8, 9,
     '{"Р":"2027-01-29"}', '{"types":[]}',
     "1) Продовжити стадію Р", "Проблем немає.", "не потрібно",
     "Стадія П закрита, акти підписано й оплачено, працюємо по Р.", DONE),
]

# фіксований ETC (ПМ не змінює прогноз, проєкт стоїть): береться з останнього живого знімка (live SQL 03.12.2026), не обчислюється
FIX = {"DEMO-05": '{"МБР":0,"ЕП":80,"П":390,"Р":570}'}

# нова версія плану: (проєкт, стадія, стара дата, нова дата, новий статус)
SCHEDULE_SHIFT = [   # (проєкт, стадія, подія, стара дата, нова дата); «документація» — дата, з якою порівнюється дедлайн прогнозу ПМа (сигнал slips)
    ("DEMO-02", "Р", "акт", "2026-12-11", "2027-01-15"),
    ("DEMO-03", "П", "акт", "2026-10-16", "2026-12-15"),
    ("DEMO-03", "Р", "акт", "2026-11-27", "2027-02-26"),
    ("DEMO-06", "П", "акт", "2026-10-09", "2026-12-18"),
    ("DEMO-06", "Р", "акт", "2026-11-20", "2027-01-29"),
    ("DEMO-07", "П", "акт", "2026-11-06", "2026-12-18"),
    ("DEMO-07", "Р", "акт", "2026-12-25", "2027-02-12"),
    ("DEMO-09", "П", "акт", "2026-11-20", "2026-12-18"),
    ("DEMO-09", "Р", "акт", "2026-12-25", "2027-02-12"),
    ("DEMO-10", "Р", "акт", "2026-12-18", "2027-01-29"),
    # першу репетицію (03.12.2026) виявила: без зсуву «документації» зелені 01, 02, 10 червоніють через slips (дедлайн прогнозу > плану)
    ("DEMO-01", "Р", "документація", "2026-12-04", "2026-12-18"),
    ("DEMO-02", "Р", "документація", "2026-11-27", "2027-01-15"),
    ("DEMO-10", "Р", "документація", "2026-12-04", "2027-01-29"),
]
# акти, підписані у вікні, і оплата: (проєкт, стадія, дата підпису, дата оплати); статус плану -> «оплачено»
ACTS_SIGNED = [
    ("DEMO-01", "П", "2026-11-06", "2026-11-20"),
    ("DEMO-02", "П", "2026-10-30", "2026-11-13"),
    ("DEMO-04", "Р", "2026-11-05", "2026-11-25"),
    ("DEMO-10", "П", "2026-10-30", "2026-11-12"),
]
# роль -> (префікс коду виконавця, кількість осіб у ролі); 10/5/3/8/4/1/4 = 35.
# Розподіл підібрано штабом 03.12.2026 (live SELECT-симуляція): мінімум місяце-виконавців понад 160 год (лишаються 2 окремі записи 17.06 DEMO-08 — 217,8 і 174,0 год одним рядком, розподілом не усуваються).
ROLES = [("Архітектор (юніор)", "ARJ", 10), ("Архітектор (сеньйор)", "ARS", 5), ("Архітектор (мідл)", "ARM", 3),
         ("Головний конструктор", "GK", 8), ("ГІП", "GIP", 4), ("ГАП", "GAP", 1), ("Керівник проекту", "PM", 4)]
# частка годин нового запису по ролях (сума 1,00)
MIX = [("Архітектор (юніор)", "ARJ", 10, 0.45), ("Головний конструктор", "GK", 8, 0.25),
       ("Архітектор (сеньйор)", "ARS", 5, 0.15), ("Керівник проекту", "PM", 4, 0.10), ("ГІП", "GIP", 4, 0.05)]


def q(s):
    return "'" + str(s).replace("'", "''") + "'"


def arr(a, cast="int"):
    return "ARRAY[" + ",".join(str(x) for x in a) + "]::" + cast + "[]"


def input_values():
    rows = []
    for (p, rp, rr, rep, mh, me, ex, nor, pa, pd, dl, blk, pl, pr, hp, pc, items) in INPUT_ROWS:
        fix = q(FIX[p]) + "::jsonb" if p in FIX else "NULL::jsonb"
        rows.append("(%s,%s,%s,%d,%s,%s,%s,%d,%d,%d,%s::jsonb,%s::jsonb,%s,%s,%s,%s,%s,%s)" % (
            q(p), arr(rp), arr(rr), rep, arr(mh, "numeric"), me, arr(ex, "numeric"), nor, pa, pd,
            q(dl), q(blk), q(pl), q(pr), q(hp), q(pc), q(items), fix))
    return ",\n  ".join(rows)


INPUT_COLS = "project_id, rp, rr, rep, mh, me, ex, no_r, pa, pd, dl, blk, pl, pr, hp, pc, items, fix"

# спільні CTE: траєкторія, години (SELECT-частина; однакова в apply і verify)
def core_ctes(from_inp):
    return """
  inp(%(cols)s) AS (%(inp)s),
  wk AS (
    SELECT i.project_id, g.n, (date '2026-11-02' + 7*(g.n-1)) AS week_start,
           i.rp[g.n] AS r_p, i.rr[g.n] AS r_r, i.rep AS r_ep, i.mh[g.n] AS mh, i.ex[g.n] AS ex, i.me, i.no_r
      FROM inp i CROSS JOIN generate_series(1,5) g(n)),
  base AS (  -- готовність у знімку 26.10 (попередня точка для першого тижня)
    SELECT project_id, ("готовність_pct"->>'ЕП')::numeric b_ep, ("готовність_pct"->>'П')::numeric b_p, ("готовність_pct"->>'Р')::numeric b_r
      FROM public.wr_weekly_snapshots
     WHERE company_id = '%(co)s' AND week_start = date '2026-10-26'),
  plh AS (
    SELECT project_id, (planned_hours_by_stage->>'ЕП')::numeric a_ep, (planned_hours_by_stage->>'П')::numeric a_p, (planned_hours_by_stage->>'Р')::numeric a_r
      FROM public.project_metrics WHERE company_id = '%(co)s'),
  dlt AS (
    SELECT w.*, b.b_ep, b.b_p, b.b_r, p.a_ep, p.a_p, p.a_r,
           w.r_p - COALESCE(lag(w.r_p) OVER (PARTITION BY w.project_id ORDER BY w.n), b.b_p) AS d_p,
           w.r_r - COALESCE(lag(w.r_r) OVER (PARTITION BY w.project_id ORDER BY w.n), b.b_r) AS d_r,
           w.r_ep - COALESCE(lag(w.r_ep) OVER (PARTITION BY w.project_id ORDER BY w.n), b.b_ep) AS d_ep
      FROM wk w JOIN base b USING (project_id) JOIN plh p USING (project_id)),
  stage_h AS (   -- години на стадію за тиждень = приріст готовності x планові години стадії x коефіцієнт (+ переробка на П)
    SELECT project_id, n, week_start, 'ЕП' AS st, greatest(d_ep,0)/100.0*a_ep*mh AS h FROM dlt
    UNION ALL SELECT project_id, n, week_start, 'П', greatest(d_p,0)/100.0*a_p*mh + ex FROM dlt
    UNION ALL SELECT project_id, n, week_start, 'Р', greatest(d_r,0)/100.0*a_r*mh FROM dlt),
  mix(role, pfx, cnt, share) AS (VALUES %(mix)s),
  log_rows AS (  -- по два записи на тиждень (вт і чт; останній тиждень — вт і ср, бо 03.12 ще триває)
    SELECT s.project_id, s.st, s.week_start, m.role, m.pfx, m.cnt,
           (s.week_start + CASE WHEN d.k=1 THEN 1 ELSE CASE WHEN s.n=5 THEN 2 ELSE 3 END END) AS dt,
           round(s.h*m.share)/2.0 AS hrs
      FROM stage_h s CROSS JOIN mix m CROSS JOIN (VALUES (1),(2)) d(k)
     WHERE s.h > 0)
""" % dict(cols=INPUT_COLS, inp="VALUES\n  " + input_values(), co=COMPANY,
           mix=",".join("(%s,%s,%d,%s)" % (q(r), q(p), c, s) for r, p, c, s in MIX))


def snake(rn, cnt):
    """Номер особи 1..cnt за «змійкою» по рядках, відсортованих за годинами за спаданням: балансує години між особами."""
    return "(1 + CASE WHEN ((%s-1)/%s)%%2 = 0 THEN (%s-1)%%%s ELSE %s-1-(%s-1)%%%s END)" % (rn, cnt, rn, cnt, cnt, rn, cnt)


def file_a():
    nvals = ",".join("(%s,%s,%d)" % (q(r), q(p), n) for r, p, n in ROLES)
    a = """-- WD.13 · пакет A (НЕ ЗАСТОСОВАНО — лише після «так» власника): поле performer_code у time_log.
-- Рішення власника 03.12.2026: 35 виконавців = нове поле performer_code; колонка «виконавець» лишається РОЛЛЮ (ключ ставки rates.posada).
-- Нова сутність дозволена (п. 14, 49). Роль виводиться з префікса коду: ARJ-01…10 (архітектор юніор), ARS-01…05 (сеньйор), ARM-01…03 (мідл),
-- GK-01…08 (головний конструктор), GIP-01…04 (ГІП), GAP-01 (ГАП), PM-01…04 (керівник проекту): 10+5+3+8+4+1+4 = 35.
-- Розподіл по ролях підібрав штаб 03.12.2026 за live-симуляцією: мінімум місяце-виконавців понад 160 год.
-- Алгоритм: у межах (роль, статус, місяць) рядки сортуються за годинами за спаданням і розкладаються на осіб «змійкою» (1..n, n..1): години між особами балансуються.
-- Backfill детермінований, годин не змінює; тригер archi_recalc_time вимикається на час UPDATE (перерахунок не потрібен) і вмикається в тій самій транзакції.
-- Відкат: sql/2026-12-03_wd13_a_performer_code_rollback.sql
ALTER TABLE public.time_log ADD COLUMN IF NOT EXISTS performer_code text;
COMMENT ON COLUMN public.time_log.performer_code IS 'Код виконавця (людини). Роль — у колонці "виконавець" (ключ ставки rates.posada). WD.13, 03.12.2026.';
ALTER TABLE public.time_log DISABLE TRIGGER archi_recalc_time;
WITH n(role, pfx, cnt) AS (VALUES %s),
     r AS (SELECT t.id, t."виконавець" AS role,
                  row_number() OVER (PARTITION BY t."виконавець", t."статус", date_trunc('month', t."дата") ORDER BY t."години" DESC, t.id) AS rn
             FROM public.time_log t WHERE t.performer_code IS NULL),
     c AS (SELECT r.id, n.pfx, %s AS p FROM r JOIN n ON n.role = r.role)
UPDATE public.time_log t SET performer_code = c.pfx || '-' || lpad(c.p::text, 2, '0') FROM c WHERE t.id = c.id;
ALTER TABLE public.time_log ENABLE TRIGGER archi_recalc_time;
""" % (nvals, snake("r.rn", "n.cnt"))
    rb = """-- WD.13 · відкат пакета A. Виконувати ПІСЛЯ відкату пакета B.
ALTER TABLE public.time_log DROP COLUMN IF EXISTS performer_code;
"""
    return a, rb


def file_b():
    sched_vals = ",".join("(%s,%s,%s,date %s,date %s)" % (q(p), q(s), q(e), q(o), q(n)) for p, s, e, o, n in SCHEDULE_SHIFT)
    act_vals = ",".join("(%s,%s,date %s,date %s)" % (q(p), q(s), q(d1), q(d2)) for p, s, d1, d2 in ACTS_SIGNED)
    b = """-- WD.13 · пакет B (НЕ ЗАСТОСОВАНО — лише після «так» власника): оновлення демо-даних 10 проєктів DEMO до 03.12.2026.
-- Джерело сценаріїв — docs/WD13_DEMO_DATA_REFRESH_DESIGN.md і рішення власника 03.12.2026 (5 зелених: 01, 02, 04, 08, 10; 5 червоних: 03, 05, 06, 07, 09).
-- ЩО РОБИТЬ (усе з позначкою demo_wd13): 1) нова версія плану актів (payment_schedule); 2) акти й оплати (money_log); 3) години (time_log, 35 виконавців);
-- 4) тижневі звіти ПМа (wr_weekly_snapshots, session_id 'demo_wd13_<проєкт>_<дата>'). Усі числа ЗВ'ЯЗАНІ формулами, не підставлені:
--    години = приріст готовності x планові години стадії x коефіцієнт; ETC = залишок готовності x планові години x коефіцієнт; оплата = акти після - надходження до.
-- id у money_log і time_log — identity GENERATED ALWAYS (виявлено першою спробою репетиції 03.12.2026, відкат чистий): id не вказується.
-- Тригери archi_recalc_* перераховують project_metrics. Не застосовувати до пакета A. Відкат: sql/2026-12-03_wd13_b_scenarios_rollback.sql
DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name='time_log' AND column_name='performer_code') THEN
    RAISE EXCEPTION 'WD13: спершу застосуй пакет A (performer_code)';
  END IF;
  IF EXISTS (SELECT 1 FROM public.time_log WHERE source='demo_wd13') OR EXISTS (SELECT 1 FROM public.money_log WHERE source='demo_wd13')
     OR EXISTS (SELECT 1 FROM public.wr_weekly_snapshots WHERE session_id LIKE 'demo_wd13_%%') THEN
    RAISE EXCEPTION 'WD13: пакет B уже застосовано (знайдено рядки demo_wd13)';
  END IF;
END $$;

-- 1) Нова версія плану актів (п. 41: зміна плану — «нова версія»; дедлайни й акти зсунуті в майбутнє; статус оплачених актів)
UPDATE public.payment_schedule ps
   SET "дата_план" = v.new_d
  FROM (VALUES %(sched)s) AS v(project_id, st, ev, old_d, new_d)
 WHERE ps.company_id = '%(co)s' AND ps.project_id = v.project_id AND ps."стадія" = v.st AND ps."подія" = v.ev AND ps."дата_план" = v.old_d;
UPDATE public.payment_schedule ps SET "статус_план" = 'оплачено'
  FROM (VALUES %(acts)s) AS v(project_id, st, d_sign, d_pay)
 WHERE ps.company_id = '%(co)s' AND ps.project_id = v.project_id AND ps."стадія" = v.st AND ps."подія" = 'акт';

-- 2) Акти (без ПДВ = сума_план / 1,2, як у наявних актах) і оплати (до рівня підписаних актів, без переплати)
INSERT INTO public.money_log (project_id, "дата", "стадія", "контрагент", "сума", "тип", "статус", source, raw_payload, company_id)
SELECT v.project_id, v.d_sign, v.st, 'Замовник', round(ps."сума_план"/1.2), 'акт_підписаний', 'confirmed', 'demo_wd13', NULL, '%(co)s'
  FROM (VALUES %(acts)s) AS v(project_id, st, d_sign, d_pay)
  JOIN public.payment_schedule ps ON ps.company_id='%(co)s' AND ps.project_id=v.project_id AND ps."стадія"=v.st AND ps."подія"='акт';
INSERT INTO public.money_log (project_id, "дата", "стадія", "контрагент", "сума", "тип", "статус", source, raw_payload, company_id)
SELECT x.project_id, x.d_pay, NULL, 'Замовник', x.gap, 'надходження_від_замовника', 'confirmed', 'demo_wd13', NULL, '%(co)s'
  FROM (SELECT v.project_id, max(v.d_pay) AS d_pay,
               (SELECT COALESCE(sum("сума"),0) FROM public.money_log m WHERE m.company_id='%(co)s' AND m.project_id=v.project_id AND m."статус"='confirmed' AND m."тип"='акт_підписаний')
             - (SELECT COALESCE(sum("сума"),0) FROM public.money_log m WHERE m.company_id='%(co)s' AND m.project_id=v.project_id AND m."статус"='confirmed' AND m."тип"='надходження_від_замовника') AS gap
          FROM (VALUES %(acts)s) AS v(project_id, st, d_sign, d_pay) GROUP BY v.project_id) x
 WHERE x.gap > 0;

-- 3) Години: приріст готовності x планові години x коефіцієнт (виконавці — ролі + performer_code), два записи на тиждень
INSERT INTO public.time_log (project_id, "дата", "стадія", "виконавець", "завдання_розділ", "години", "статус", source, raw_payload, company_id, performer_code)
WITH %(core)s
SELECT l.project_id, l.dt, l.st, l.role,
       CASE WHEN l.st = 'Р' AND l.role = 'Головний конструктор' THEN 'ПОБ - Проект організації будівництва'
            WHEN l.role = 'Головний конструктор' THEN 'КР (Конструктивні рішення)'
            ELSE 'АР (Архітектурні рішення)' END,
       l.hrs, 'confirmed', 'demo_wd13', NULL, '%(co)s', l.pfx || '-' || lpad(%(pcnew)s::text, 2, '0')
  FROM (SELECT x.*, row_number() OVER (PARTITION BY x.role, date_trunc('month', x.dt) ORDER BY x.hrs DESC, x.project_id, x.dt, x.st) AS rn FROM log_rows x WHERE x.hrs > 0) l;

-- 4) Тижневі звіти ПМа: готовність, ETC_прогноз по стадіях (залишок x планові години x коефіцієнт; DEMO-09 без ETC по Р з 3-го тижня — S-01)
INSERT INTO public.wr_weekly_snapshots (company_id, project_id, week_start, session_id, "готовність_pct", "залишок_прогноз_год", "ймовірність_акту", "ймовірність_документації",
       plans_next_week, problems, help_needed, pm_comment, item_statuses, "залишок_прогноз_по_стадіях", "дедлайн_прогноз_по_стадіях", "блокер")
WITH %(core2)s
SELECT '%(co)s', w.project_id, w.week_start, 'demo_wd13_' || w.project_id || '_' || to_char(w.week_start, 'YYYYMMDD'),
       jsonb_build_object('МБР',100,'ЕП',w.r_ep,'П',w.r_p,'Р',w.r_r),
       CASE WHEN w.no_r > 0 AND w.n >= w.no_r AND w.r_r < 100 THEN NULL ELSE e.etc_sum END,
       i.pa, i.pd, i.pl,
       CASE WHEN w.project_id = 'DEMO-06' AND w.n <= 3 THEN 'Стадію П передано на експертизу, чекаємо зауваження.'
            WHEN w.project_id = 'DEMO-06' AND w.n = 5 THEN 'Закриваємо зауваження експертизи по П.'
            ELSE i.pr END,
       i.hp, i.pc, i.items::jsonb,
       CASE WHEN w.no_r > 0 AND w.n >= w.no_r AND w.r_r < 100 THEN e.etc_json - 'Р' ELSE e.etc_json END,
       i.dl, i.blk
  FROM wk w JOIN inp i USING (project_id)
  JOIN plh p USING (project_id)
  CROSS JOIN LATERAL (SELECT
       COALESCE(i.fix, jsonb_build_object('МБР',0,
         'ЕП', CASE WHEN w.r_ep>=100 THEN 0 ELSE (round(p.a_ep*(1-w.r_ep/100.0)*w.me/5)*5)::int END,
         'П',  CASE WHEN w.r_p>=100 THEN 0 ELSE (round(p.a_p*(1-w.r_p/100.0)*w.me/5)*5)::int END,
         'Р',  CASE WHEN w.r_r>=100 THEN 0 ELSE (round(p.a_r*(1-w.r_r/100.0)*w.me/5)*5)::int END)) AS etc_json,
       COALESCE((i.fix->>'ЕП')::int + (i.fix->>'П')::int + (i.fix->>'Р')::int, CASE WHEN w.r_ep>=100 THEN 0 ELSE (round(p.a_ep*(1-w.r_ep/100.0)*w.me/5)*5)::int END
      + CASE WHEN w.r_p>=100 THEN 0 ELSE (round(p.a_p*(1-w.r_p/100.0)*w.me/5)*5)::int END
      + CASE WHEN w.r_r>=100 THEN 0 ELSE (round(p.a_r*(1-w.r_r/100.0)*w.me/5)*5)::int END) AS etc_sum) e
 WHERE NOT EXISTS (SELECT 1 FROM public.wr_weekly_snapshots s WHERE s.company_id='%(co)s' AND s.project_id=w.project_id AND s.week_start=w.week_start);
""" % dict(co=COMPANY, sched=sched_vals, acts=act_vals, core=core_ctes(True).strip(),
           core2=core_ctes(True).strip(), pcnew=snake('l.rn', 'l.cnt'))
    # у INSERT №4 потрібні тільки inp, wk, base, pl (решта CTE не використовується, але лишається однаковою — для узгодженості)
    rb_sched = ",".join("(%s,%s,%s,date %s,date %s)" % (q(p), q(s), q(e), q(o), q(n)) for p, s, e, o, n in SCHEDULE_SHIFT)
    rb = """-- WD.13 · відкат пакета B: видаляє лише рядки demo_wd13 і повертає старі дати/статуси плану актів.
DELETE FROM public.wr_weekly_snapshots WHERE company_id='%(co)s' AND session_id LIKE 'demo_wd13_%%';
DELETE FROM public.time_log  WHERE company_id='%(co)s' AND source='demo_wd13';
DELETE FROM public.money_log WHERE company_id='%(co)s' AND source='demo_wd13';
UPDATE public.payment_schedule ps SET "дата_план" = v.old_d
  FROM (VALUES %(sched)s) AS v(project_id, st, ev, old_d, new_d)
 WHERE ps.company_id='%(co)s' AND ps.project_id=v.project_id AND ps."стадія"=v.st AND ps."подія"=v.ev AND ps."дата_план"=v.new_d;
UPDATE public.payment_schedule ps SET "статус_план" = 'заплановано'
  FROM (VALUES %(acts)s) AS v(project_id, st, d_sign, d_pay)
 WHERE ps.company_id='%(co)s' AND ps.project_id=v.project_id AND ps."стадія"=v.st AND ps."подія"='акт';
""" % dict(co=COMPANY, sched=rb_sched, acts=act_vals)
    return b, rb


def file_verify():
    core = core_ctes(True).strip()
    v = """-- WD.13 · SELECT-перевірка (ТІЛЬКИ ЧИТАННЯ): моделює результат пакета B без запису. Ті самі CTE, що в пакеті B (генерується scripts/gen_wd13_sql.py).
-- Виводить один рядок на проєкт: години, які буде додано, нові AC/EAC, приріст E-02 за останній тиждень і витрати за rates (по ролях), індекс P-10.
WITH %(core)s,
  rt AS (SELECT posada, razom_grn_god FROM public.rates WHERE company_id='%(co)s'),
  hrs AS (SELECT l.project_id, l.dt, l.st, l.role, l.hrs, l.hrs*r.razom_grn_god AS cost FROM log_rows l JOIN rt r ON r.posada=l.role WHERE l.hrs>0),
  e02 AS (  -- E-02 по тижнях: Σ(готовність стадії x планові години) / Σ планових годин (МБР 100%%)
    SELECT w.project_id, w.n, w.week_start,
           (p.a_mbr*100 + p.a_ep*w.r_ep + p.a_p*w.r_p + p.a_r*w.r_r)/(p.a_mbr+p.a_ep+p.a_p+p.a_r) AS e
      FROM wk w JOIN (SELECT project_id, (planned_hours_by_stage->>'МБР')::numeric a_mbr, a_ep, a_p, a_r FROM public.project_metrics JOIN plh USING (project_id) WHERE company_id='%(co)s') p USING (project_id))
SELECT i.project_id,
       (SELECT round(sum(h.hrs),1) FROM hrs h WHERE h.project_id=i.project_id) AS hours_added,
       pm.actual_hours AS ac_now,
       round(pm.actual_hours + COALESCE((SELECT sum(h.hrs) FROM hrs h WHERE h.project_id=i.project_id),0),1) AS ac_after,
       COALESCE((i.fix->>'ЕП')::numeric + (i.fix->>'П')::numeric + (i.fix->>'Р')::numeric, (SELECT (round(p.a_ep*(1-w.r_ep/100.0)*w.me/5)*5 + round(p.a_p*(1-w.r_p/100.0)*w.me/5)*5
               + CASE WHEN w.no_r>0 AND w.r_r<100 THEN 0 ELSE round(p.a_r*(1-w.r_r/100.0)*w.me/5)*5 END)::numeric
          FROM wk w JOIN plh p USING (project_id) WHERE w.project_id=i.project_id AND w.n=5)) AS etc_after,
       pm.planned_hours AS bac,
       (SELECT round(e.e,2) FROM e02 e WHERE e.project_id=i.project_id AND e.n=4) AS e02_w4,
       (SELECT round(e.e,2) FROM e02 e WHERE e.project_id=i.project_id AND e.n=5) AS e02_w5,
       (SELECT round(sum(h.cost)) FROM hrs h WHERE h.project_id=i.project_id AND h.dt >= date '2026-11-30') AS cost_w5,
       round(greatest((SELECT e.e FROM e02 e WHERE e.project_id=i.project_id AND e.n=5)-(SELECT e.e FROM e02 e WHERE e.project_id=i.project_id AND e.n=4),0)/100.0*pm.contract_amount) AS budget_w5
  FROM inp i JOIN public.project_metrics pm ON pm.project_id=i.project_id AND pm.company_id='%(co)s'
 ORDER BY 1;
""" % dict(core=core, co=COMPANY)
    return v


def file_rehearsal(a, b):
    rb_a = a
    checks = """
DO $rehearsal$
DECLARE r jsonb;
BEGIN
  SELECT jsonb_build_object(
    'time_log_wd13_rows', (SELECT count(*) FROM public.time_log WHERE source='demo_wd13'),
    'time_log_wd13_hours', (SELECT round(sum("години"),1) FROM public.time_log WHERE source='demo_wd13'),
    'snapshots_wd13', (SELECT count(*) FROM public.wr_weekly_snapshots WHERE session_id LIKE 'demo_wd13_%%'),
    'money_wd13', (SELECT jsonb_object_agg("тип", n) FROM (SELECT "тип", count(*) n FROM public.money_log WHERE source='demo_wd13' GROUP BY 1) t),
    'performers_distinct_all', (SELECT count(DISTINCT performer_code) FROM public.time_log WHERE "статус"='confirmed'),
    'performers_null_codes', (SELECT count(*) FROM public.time_log WHERE performer_code IS NULL OR performer_code LIKE 'UNK%%'),
    'workload_fact_hours', (SELECT round(sum(actual_hours),1) FROM public.project_metrics WHERE company_id='%(co)s'),
    'workload_forecast_hours', (SELECT sum(etc_forecast_total_hours) FROM public.project_metrics WHERE company_id='%(co)s'),
    'plan_year_hours', (SELECT value FROM public.company_thresholds WHERE company_id='%(co)s' AND key='plan_year_hours'),
    'status_by_project', (SELECT jsonb_object_agg(e->>'project_id', e->>'status') FROM jsonb_array_elements(public.archi_project_signals('%(co)s'::uuid, date '2026-12-03')) e),
    'signals_by_project', (SELECT jsonb_object_agg(e->>'project_id', (SELECT coalesce(jsonb_agg(s->>'code'), '[]'::jsonb) FROM jsonb_array_elements(e->'signals') s)) FROM jsonb_array_elements(public.archi_project_signals('%(co)s'::uuid, date '2026-12-03')) e),
    'metrics', (SELECT jsonb_agg(jsonb_build_object('p', project_id, 'ac', actual_hours, 'etc', etc_forecast_total_hours, 'acts', acts_amount, 'received', money_received, 'rent_f', profitability_forecast_pct, 'rent_p', profitability_plan_pct) ORDER BY project_id) FROM public.project_metrics WHERE company_id='%(co)s')
  ) INTO r;
  RAISE EXCEPTION 'WD13_REHEARSAL_OK_ROLLED_BACK %%', r::text;
END
$rehearsal$;
""" % dict(co=COMPANY)
    head = """-- WD.13 · РЕПЕТИЦІЯ (НЕ ВИКОНУВАЛАСЬ): пакети A+B в одній транзакції з примусовим відкатом (як у RELEASE_PLAN §225).
-- Виконувати ОДНИМ викликом (execute_sql) — кінцевий RAISE EXCEPTION скасовує все. Результат перевірок — у тексті помилки WD13_REHEARSAL_OK_ROLLED_BACK.
-- Генерується scripts/gen_wd13_sql.py з файлів A і B. Живу базу не змінює (транзакція відкочується), але ВИКОНУВАТИ — лише за «так» власника (стоп-тригер п. 18).
"""
    return head + a + "\n" + b + "\n" + checks


def write(name, text):
    path = os.path.join(OUT, name)
    with open(path, "w", encoding="utf-8") as f:
        f.write(text)
    print(name, len(text.encode("utf-8")), "байт")


if __name__ == "__main__":
    a, a_rb = file_a()
    b, b_rb = file_b()
    write("2026-12-03_wd13_a_performer_code.sql", a)
    write("2026-12-03_wd13_a_performer_code_rollback.sql", a_rb)
    write("2026-12-03_wd13_b_scenarios.sql", b)
    write("2026-12-03_wd13_b_scenarios_rollback.sql", b_rb)
    write("2026-12-03_wd13_c_rehearsal.sql", file_rehearsal(a, b))
    write("2026-12-03_wd13_d_verify_select_only.sql", file_verify())
