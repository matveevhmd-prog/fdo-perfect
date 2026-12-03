-- WD.13 · РЕПЕТИЦІЯ (НЕ ВИКОНУВАЛАСЬ): пакети A+B в одній транзакції з примусовим відкатом (як у RELEASE_PLAN §225).
-- Виконувати ОДНИМ викликом (execute_sql) — кінцевий RAISE EXCEPTION скасовує все. Результат перевірок — у тексті помилки WD13_REHEARSAL_OK_ROLLED_BACK.
-- Генерується scripts/gen_wd13_sql.py з файлів A і B. Живу базу не змінює (транзакція відкочується), але ВИКОНУВАТИ — лише за «так» власника (стоп-тригер п. 18).
-- WD.13 · пакет A (НЕ ЗАСТОСОВАНО — лише після «так» власника): поле performer_code у time_log.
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
WITH n(role, pfx, cnt) AS (VALUES ('Архітектор (юніор)','ARJ',10),('Архітектор (сеньйор)','ARS',5),('Архітектор (мідл)','ARM',3),('Головний конструктор','GK',8),('ГІП','GIP',4),('ГАП','GAP',1),('Керівник проекту','PM',4)),
     r AS (SELECT t.id, t."виконавець" AS role,
                  row_number() OVER (PARTITION BY t."виконавець", t."статус", date_trunc('month', t."дата") ORDER BY t."години" DESC, t.id) AS rn
             FROM public.time_log t WHERE t.performer_code IS NULL),
     c AS (SELECT r.id, n.pfx, (1 + CASE WHEN ((r.rn-1)/n.cnt)%2 = 0 THEN (r.rn-1)%n.cnt ELSE n.cnt-1-(r.rn-1)%n.cnt END) AS p FROM r JOIN n ON n.role = r.role)
UPDATE public.time_log t SET performer_code = c.pfx || '-' || lpad(c.p::text, 2, '0') FROM c WHERE t.id = c.id;
ALTER TABLE public.time_log ENABLE TRIGGER archi_recalc_time;

-- WD.13 · пакет B (НЕ ЗАСТОСОВАНО — лише після «так» власника): оновлення демо-даних 10 проєктів DEMO до 03.12.2026.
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
     OR EXISTS (SELECT 1 FROM public.wr_weekly_snapshots WHERE session_id LIKE 'demo_wd13_%') THEN
    RAISE EXCEPTION 'WD13: пакет B уже застосовано (знайдено рядки demo_wd13)';
  END IF;
END $$;

-- 1) Нова версія плану актів (п. 41: зміна плану — «нова версія»; дедлайни й акти зсунуті в майбутнє; статус оплачених актів)
UPDATE public.payment_schedule ps
   SET "дата_план" = v.new_d
  FROM (VALUES ('DEMO-02','Р','акт',date '2026-12-11',date '2027-01-15'),('DEMO-03','П','акт',date '2026-10-16',date '2026-12-15'),('DEMO-03','Р','акт',date '2026-11-27',date '2027-02-26'),('DEMO-06','П','акт',date '2026-10-09',date '2026-12-18'),('DEMO-06','Р','акт',date '2026-11-20',date '2027-01-29'),('DEMO-07','П','акт',date '2026-11-06',date '2026-12-18'),('DEMO-07','Р','акт',date '2026-12-25',date '2027-02-12'),('DEMO-09','П','акт',date '2026-11-20',date '2026-12-18'),('DEMO-09','Р','акт',date '2026-12-25',date '2027-02-12'),('DEMO-10','Р','акт',date '2026-12-18',date '2027-01-29'),('DEMO-01','Р','документація',date '2026-12-04',date '2026-12-18'),('DEMO-02','Р','документація',date '2026-11-27',date '2027-01-15'),('DEMO-10','Р','документація',date '2026-12-04',date '2027-01-29')) AS v(project_id, st, ev, old_d, new_d)
 WHERE ps.company_id = '00000000-0000-4000-8000-000000000001' AND ps.project_id = v.project_id AND ps."стадія" = v.st AND ps."подія" = v.ev AND ps."дата_план" = v.old_d;
UPDATE public.payment_schedule ps SET "статус_план" = 'оплачено'
  FROM (VALUES ('DEMO-01','П',date '2026-11-06',date '2026-11-20'),('DEMO-02','П',date '2026-10-30',date '2026-11-13'),('DEMO-04','Р',date '2026-11-05',date '2026-11-25'),('DEMO-10','П',date '2026-10-30',date '2026-11-12')) AS v(project_id, st, d_sign, d_pay)
 WHERE ps.company_id = '00000000-0000-4000-8000-000000000001' AND ps.project_id = v.project_id AND ps."стадія" = v.st AND ps."подія" = 'акт';

-- 2) Акти (без ПДВ = сума_план / 1,2, як у наявних актах) і оплати (до рівня підписаних актів, без переплати)
INSERT INTO public.money_log (project_id, "дата", "стадія", "контрагент", "сума", "тип", "статус", source, raw_payload, company_id)
SELECT v.project_id, v.d_sign, v.st, 'Замовник', round(ps."сума_план"/1.2), 'акт_підписаний', 'confirmed', 'demo_wd13', NULL, '00000000-0000-4000-8000-000000000001'
  FROM (VALUES ('DEMO-01','П',date '2026-11-06',date '2026-11-20'),('DEMO-02','П',date '2026-10-30',date '2026-11-13'),('DEMO-04','Р',date '2026-11-05',date '2026-11-25'),('DEMO-10','П',date '2026-10-30',date '2026-11-12')) AS v(project_id, st, d_sign, d_pay)
  JOIN public.payment_schedule ps ON ps.company_id='00000000-0000-4000-8000-000000000001' AND ps.project_id=v.project_id AND ps."стадія"=v.st AND ps."подія"='акт';
INSERT INTO public.money_log (project_id, "дата", "стадія", "контрагент", "сума", "тип", "статус", source, raw_payload, company_id)
SELECT x.project_id, x.d_pay, NULL, 'Замовник', x.gap, 'надходження_від_замовника', 'confirmed', 'demo_wd13', NULL, '00000000-0000-4000-8000-000000000001'
  FROM (SELECT v.project_id, max(v.d_pay) AS d_pay,
               (SELECT COALESCE(sum("сума"),0) FROM public.money_log m WHERE m.company_id='00000000-0000-4000-8000-000000000001' AND m.project_id=v.project_id AND m."статус"='confirmed' AND m."тип"='акт_підписаний')
             - (SELECT COALESCE(sum("сума"),0) FROM public.money_log m WHERE m.company_id='00000000-0000-4000-8000-000000000001' AND m.project_id=v.project_id AND m."статус"='confirmed' AND m."тип"='надходження_від_замовника') AS gap
          FROM (VALUES ('DEMO-01','П',date '2026-11-06',date '2026-11-20'),('DEMO-02','П',date '2026-10-30',date '2026-11-13'),('DEMO-04','Р',date '2026-11-05',date '2026-11-25'),('DEMO-10','П',date '2026-10-30',date '2026-11-12')) AS v(project_id, st, d_sign, d_pay) GROUP BY v.project_id) x
 WHERE x.gap > 0;

-- 3) Години: приріст готовності x планові години x коефіцієнт (виконавці — ролі + performer_code), два записи на тиждень
INSERT INTO public.time_log (project_id, "дата", "стадія", "виконавець", "завдання_розділ", "години", "статус", source, raw_payload, company_id, performer_code)
WITH inp(project_id, rp, rr, rep, mh, me, ex, no_r, pa, pd, dl, blk, pl, pr, hp, pc, items, fix) AS (VALUES
  ('DEMO-01',ARRAY[100,100,100,100,100]::int[],ARRAY[63,65,68,70,80]::int[],100,ARRAY[0.8,0.8,0.8,0.8,0.8]::numeric[],0.8,ARRAY[0,0,0,0,0]::numeric[],0,9,8,'{"Р":"2026-12-18"}'::jsonb,'{"types":[]}'::jsonb,'1) Закрити розділ ОВіК після виходу субпідрядника; 2) Продовжити стадію Р','Невелика затримка погодження з замовником, на терміни не впливає. Субпідрядник по ОВіК не починає роботу, чекає аванс.','не потрібно','Стадія П закрита, акт підписано, стадія Р іде за планом.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
  ('DEMO-02',ARRAY[92,100,100,100,100]::int[],ARRAY[20,18,24,30,40]::int[],100,ARRAY[0.8,0.8,0.8,0.8,0.8]::numeric[],0.8,ARRAY[0,0,0,0,0]::numeric[],0,6,6,'{"Р":"2027-01-15"}'::jsonb,'{"types":[]}'::jsonb,'1) Узгодити склад аркушів Р із замовником; 2) Продовжити стадію Р','Проблем немає.','не потрібно','Стадія П закрита, акт підписано, працюємо по Р.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
  ('DEMO-03',ARRAY[69,71,72,74,75]::int[],ARRAY[17,18,20,22,24]::int[],100,ARRAY[1.9,1.9,1.9,1.9,1.9]::numeric[],1.6,ARRAY[0,0,0,0,0]::numeric[],0,3,3,'{"П":"2026-12-15","Р":"2027-02-26"}'::jsonb,'{"types":[]}'::jsonb,'1) Погодити із замовником нове планування; 2) Скласти перелік змін для додаткової угоди','Замовник повторно змінив планування, годин більше, ніж у Кошторисі.','Обговорити із замовником додаткову угоду на зміну планування','Годин іде більше плану, зміна ТЗ зафіксована.','[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]',NULL::jsonb),
  ('DEMO-04',ARRAY[100,100,100,100,100]::int[],ARRAY[100,100,100,100,100]::int[],100,ARRAY[1.0,1.0,1.0,1.0,1.0]::numeric[],0.0,ARRAY[0,0,0,0,0]::numeric[],0,9,10,'{}'::jsonb,'{"types":[]}'::jsonb,'Чекаємо оплати по актах','Проблем немає.','не потрібно','Проєкт завершено: усі стадії здано.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
  ('DEMO-05',ARRAY[10,10,10,10,10]::int[],ARRAY[0,0,0,0,0]::int[],70,ARRAY[1.0,1.0,1.0,1.0,1.0]::numeric[],1.0,ARRAY[0,0,0,0,0]::numeric[],0,2,2,'{"ЕП":"2026-11-27","П":"2026-12-02","Р":"2027-02-12"}'::jsonb,'{"need":"перевести архітектора з іншого проєкту і профінансувати аванс, або погодити із замовником перенесення дедлайну","since":"2026-09-15","types":["люди","гроші"]}'::jsonb,'1) Знайти архітектора; 2) Погодити аванс','','Рішення власника: люди та аванс','Роботи на проєкті немає: блокер триває.','[]','{"МБР":0,"ЕП":80,"П":390,"Р":570}'::jsonb),
  ('DEMO-06',ARRAY[100,100,100,85,90]::int[],ARRAY[6,7,9,10,12]::int[],100,ARRAY[1.0,1.0,1.0,1.0,1.0]::numeric[],1.0,ARRAY[0,0,0,36,26]::numeric[],0,5,5,'{"П":"2026-12-18","Р":"2027-01-18"}'::jsonb,'{"types":[]}'::jsonb,'1) Закрити зауваження експертизи по П; 2) Продовжити стадію Р','Стадію П повернула експертиза на доопрацювання, готовність П впала зі 100% до 85%.','не потрібно','Закриваємо зауваження експертизи по П.','[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]',NULL::jsonb),
  ('DEMO-07',ARRAY[66,68,70,72,74]::int[],ARRAY[10,11,12,13,14]::int[],100,ARRAY[2.0,2.0,2.0,2.0,2.0]::numeric[],1.5,ARRAY[0,0,0,0,0]::numeric[],0,4,4,'{"П":"2026-12-18","Р":"2027-02-12"}'::jsonb,'{"types":[]}'::jsonb,'1) Погодити із замовником зміну обсягу; 2) Скласти перелік змін для додаткової угоди','Додаткові узгодження з експлуатуючою організацією збільшили трудомісткість П.','Прошу обговорити із замовником оплату додаткових змін','Годин іде більше плану, фіксую причини.','[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]',NULL::jsonb),
  ('DEMO-08',ARRAY[100,100,100,100,100]::int[],ARRAY[100,100,100,100,100]::int[],100,ARRAY[1.0,1.0,1.0,1.0,1.0]::numeric[],0.0,ARRAY[0,0,0,0,0]::numeric[],0,10,10,'{}'::jsonb,'{"types":[]}'::jsonb,'Проєкт завершено','Проєкт завершено: усі стадії здано, акти підписано й оплачено. Проблем немає.','не потрібно','Усі стадії здано.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
  ('DEMO-09',ARRAY[53,57,60,63,65]::int[],ARRAY[5,6,8,9,10]::int[],100,ARRAY[1.1,1.1,1.1,1.1,0.0]::numeric[],1.2,ARRAY[0,0,0,0,0]::numeric[],3,7,6,'{"П":"2026-12-18","Р":"2027-02-12"}'::jsonb,'{"types":[]}'::jsonb,'1) Довести готовність П до 70%','','Потрібне рішення замовника щодо комплектації стадії Р','Залишок по Р оцінити не можу: відповіді нема.','[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]',NULL::jsonb),
  ('DEMO-10',ARRAY[100,100,100,100,100]::int[],ARRAY[28,31,35,40,45]::int[],100,ARRAY[0.8,0.8,0.8,0.8,0.8]::numeric[],0.8,ARRAY[0,0,0,0,0]::numeric[],0,8,9,'{"Р":"2027-01-29"}'::jsonb,'{"types":[]}'::jsonb,'1) Продовжити стадію Р','Проблем немає.','не потрібно','Стадія П закрита, акти підписано й оплачено, працюємо по Р.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb)),
  wk AS (
    SELECT i.project_id, g.n, (date '2026-11-02' + 7*(g.n-1)) AS week_start,
           i.rp[g.n] AS r_p, i.rr[g.n] AS r_r, i.rep AS r_ep, i.mh[g.n] AS mh, i.ex[g.n] AS ex, i.me, i.no_r
      FROM inp i CROSS JOIN generate_series(1,5) g(n)),
  base AS (  -- готовність у знімку 26.10 (попередня точка для першого тижня)
    SELECT project_id, ("готовність_pct"->>'ЕП')::numeric b_ep, ("готовність_pct"->>'П')::numeric b_p, ("готовність_pct"->>'Р')::numeric b_r
      FROM public.wr_weekly_snapshots
     WHERE company_id = '00000000-0000-4000-8000-000000000001' AND week_start = date '2026-10-26'),
  plh AS (
    SELECT project_id, (planned_hours_by_stage->>'ЕП')::numeric a_ep, (planned_hours_by_stage->>'П')::numeric a_p, (planned_hours_by_stage->>'Р')::numeric a_r
      FROM public.project_metrics WHERE company_id = '00000000-0000-4000-8000-000000000001'),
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
  mix(role, pfx, cnt, share) AS (VALUES ('Архітектор (юніор)','ARJ',10,0.45),('Головний конструктор','GK',8,0.25),('Архітектор (сеньйор)','ARS',5,0.15),('Керівник проекту','PM',4,0.1),('ГІП','GIP',4,0.05)),
  log_rows AS (  -- по два записи на тиждень (вт і чт; останній тиждень — вт і ср, бо 03.12 ще триває)
    SELECT s.project_id, s.st, s.week_start, m.role, m.pfx, m.cnt,
           (s.week_start + CASE WHEN d.k=1 THEN 1 ELSE CASE WHEN s.n=5 THEN 2 ELSE 3 END END) AS dt,
           round(s.h*m.share)/2.0 AS hrs
      FROM stage_h s CROSS JOIN mix m CROSS JOIN (VALUES (1),(2)) d(k)
     WHERE s.h > 0)
SELECT l.project_id, l.dt, l.st, l.role,
       CASE WHEN l.st = 'Р' AND l.role = 'Головний конструктор' THEN 'ПОБ - Проект організації будівництва'
            WHEN l.role = 'Головний конструктор' THEN 'КР (Конструктивні рішення)'
            ELSE 'АР (Архітектурні рішення)' END,
       l.hrs, 'confirmed', 'demo_wd13', NULL, '00000000-0000-4000-8000-000000000001', l.pfx || '-' || lpad((1 + CASE WHEN ((l.rn-1)/l.cnt)%2 = 0 THEN (l.rn-1)%l.cnt ELSE l.cnt-1-(l.rn-1)%l.cnt END)::text, 2, '0')
  FROM (SELECT x.*, row_number() OVER (PARTITION BY x.role, date_trunc('month', x.dt) ORDER BY x.hrs DESC, x.project_id, x.dt, x.st) AS rn FROM log_rows x WHERE x.hrs > 0) l;

-- 4) Тижневі звіти ПМа: готовність, ETC_прогноз по стадіях (залишок x планові години x коефіцієнт; DEMO-09 без ETC по Р з 3-го тижня — S-01)
INSERT INTO public.wr_weekly_snapshots (company_id, project_id, week_start, session_id, "готовність_pct", "залишок_прогноз_год", "ймовірність_акту", "ймовірність_документації",
       plans_next_week, problems, help_needed, pm_comment, item_statuses, "залишок_прогноз_по_стадіях", "дедлайн_прогноз_по_стадіях", "блокер")
WITH inp(project_id, rp, rr, rep, mh, me, ex, no_r, pa, pd, dl, blk, pl, pr, hp, pc, items, fix) AS (VALUES
  ('DEMO-01',ARRAY[100,100,100,100,100]::int[],ARRAY[63,65,68,70,80]::int[],100,ARRAY[0.8,0.8,0.8,0.8,0.8]::numeric[],0.8,ARRAY[0,0,0,0,0]::numeric[],0,9,8,'{"Р":"2026-12-18"}'::jsonb,'{"types":[]}'::jsonb,'1) Закрити розділ ОВіК після виходу субпідрядника; 2) Продовжити стадію Р','Невелика затримка погодження з замовником, на терміни не впливає. Субпідрядник по ОВіК не починає роботу, чекає аванс.','не потрібно','Стадія П закрита, акт підписано, стадія Р іде за планом.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
  ('DEMO-02',ARRAY[92,100,100,100,100]::int[],ARRAY[20,18,24,30,40]::int[],100,ARRAY[0.8,0.8,0.8,0.8,0.8]::numeric[],0.8,ARRAY[0,0,0,0,0]::numeric[],0,6,6,'{"Р":"2027-01-15"}'::jsonb,'{"types":[]}'::jsonb,'1) Узгодити склад аркушів Р із замовником; 2) Продовжити стадію Р','Проблем немає.','не потрібно','Стадія П закрита, акт підписано, працюємо по Р.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
  ('DEMO-03',ARRAY[69,71,72,74,75]::int[],ARRAY[17,18,20,22,24]::int[],100,ARRAY[1.9,1.9,1.9,1.9,1.9]::numeric[],1.6,ARRAY[0,0,0,0,0]::numeric[],0,3,3,'{"П":"2026-12-15","Р":"2027-02-26"}'::jsonb,'{"types":[]}'::jsonb,'1) Погодити із замовником нове планування; 2) Скласти перелік змін для додаткової угоди','Замовник повторно змінив планування, годин більше, ніж у Кошторисі.','Обговорити із замовником додаткову угоду на зміну планування','Годин іде більше плану, зміна ТЗ зафіксована.','[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]',NULL::jsonb),
  ('DEMO-04',ARRAY[100,100,100,100,100]::int[],ARRAY[100,100,100,100,100]::int[],100,ARRAY[1.0,1.0,1.0,1.0,1.0]::numeric[],0.0,ARRAY[0,0,0,0,0]::numeric[],0,9,10,'{}'::jsonb,'{"types":[]}'::jsonb,'Чекаємо оплати по актах','Проблем немає.','не потрібно','Проєкт завершено: усі стадії здано.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
  ('DEMO-05',ARRAY[10,10,10,10,10]::int[],ARRAY[0,0,0,0,0]::int[],70,ARRAY[1.0,1.0,1.0,1.0,1.0]::numeric[],1.0,ARRAY[0,0,0,0,0]::numeric[],0,2,2,'{"ЕП":"2026-11-27","П":"2026-12-02","Р":"2027-02-12"}'::jsonb,'{"need":"перевести архітектора з іншого проєкту і профінансувати аванс, або погодити із замовником перенесення дедлайну","since":"2026-09-15","types":["люди","гроші"]}'::jsonb,'1) Знайти архітектора; 2) Погодити аванс','','Рішення власника: люди та аванс','Роботи на проєкті немає: блокер триває.','[]','{"МБР":0,"ЕП":80,"П":390,"Р":570}'::jsonb),
  ('DEMO-06',ARRAY[100,100,100,85,90]::int[],ARRAY[6,7,9,10,12]::int[],100,ARRAY[1.0,1.0,1.0,1.0,1.0]::numeric[],1.0,ARRAY[0,0,0,36,26]::numeric[],0,5,5,'{"П":"2026-12-18","Р":"2027-01-18"}'::jsonb,'{"types":[]}'::jsonb,'1) Закрити зауваження експертизи по П; 2) Продовжити стадію Р','Стадію П повернула експертиза на доопрацювання, готовність П впала зі 100% до 85%.','не потрібно','Закриваємо зауваження експертизи по П.','[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]',NULL::jsonb),
  ('DEMO-07',ARRAY[66,68,70,72,74]::int[],ARRAY[10,11,12,13,14]::int[],100,ARRAY[2.0,2.0,2.0,2.0,2.0]::numeric[],1.5,ARRAY[0,0,0,0,0]::numeric[],0,4,4,'{"П":"2026-12-18","Р":"2027-02-12"}'::jsonb,'{"types":[]}'::jsonb,'1) Погодити із замовником зміну обсягу; 2) Скласти перелік змін для додаткової угоди','Додаткові узгодження з експлуатуючою організацією збільшили трудомісткість П.','Прошу обговорити із замовником оплату додаткових змін','Годин іде більше плану, фіксую причини.','[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]',NULL::jsonb),
  ('DEMO-08',ARRAY[100,100,100,100,100]::int[],ARRAY[100,100,100,100,100]::int[],100,ARRAY[1.0,1.0,1.0,1.0,1.0]::numeric[],0.0,ARRAY[0,0,0,0,0]::numeric[],0,10,10,'{}'::jsonb,'{"types":[]}'::jsonb,'Проєкт завершено','Проєкт завершено: усі стадії здано, акти підписано й оплачено. Проблем немає.','не потрібно','Усі стадії здано.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
  ('DEMO-09',ARRAY[53,57,60,63,65]::int[],ARRAY[5,6,8,9,10]::int[],100,ARRAY[1.1,1.1,1.1,1.1,0.0]::numeric[],1.2,ARRAY[0,0,0,0,0]::numeric[],3,7,6,'{"П":"2026-12-18","Р":"2027-02-12"}'::jsonb,'{"types":[]}'::jsonb,'1) Довести готовність П до 70%','','Потрібне рішення замовника щодо комплектації стадії Р','Залишок по Р оцінити не можу: відповіді нема.','[{"status":"done","item_number":1},{"status":"not_done","item_number":2}]',NULL::jsonb),
  ('DEMO-10',ARRAY[100,100,100,100,100]::int[],ARRAY[28,31,35,40,45]::int[],100,ARRAY[0.8,0.8,0.8,0.8,0.8]::numeric[],0.8,ARRAY[0,0,0,0,0]::numeric[],0,8,9,'{"Р":"2027-01-29"}'::jsonb,'{"types":[]}'::jsonb,'1) Продовжити стадію Р','Проблем немає.','не потрібно','Стадія П закрита, акти підписано й оплачено, працюємо по Р.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb)),
  wk AS (
    SELECT i.project_id, g.n, (date '2026-11-02' + 7*(g.n-1)) AS week_start,
           i.rp[g.n] AS r_p, i.rr[g.n] AS r_r, i.rep AS r_ep, i.mh[g.n] AS mh, i.ex[g.n] AS ex, i.me, i.no_r
      FROM inp i CROSS JOIN generate_series(1,5) g(n)),
  base AS (  -- готовність у знімку 26.10 (попередня точка для першого тижня)
    SELECT project_id, ("готовність_pct"->>'ЕП')::numeric b_ep, ("готовність_pct"->>'П')::numeric b_p, ("готовність_pct"->>'Р')::numeric b_r
      FROM public.wr_weekly_snapshots
     WHERE company_id = '00000000-0000-4000-8000-000000000001' AND week_start = date '2026-10-26'),
  plh AS (
    SELECT project_id, (planned_hours_by_stage->>'ЕП')::numeric a_ep, (planned_hours_by_stage->>'П')::numeric a_p, (planned_hours_by_stage->>'Р')::numeric a_r
      FROM public.project_metrics WHERE company_id = '00000000-0000-4000-8000-000000000001'),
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
  mix(role, pfx, cnt, share) AS (VALUES ('Архітектор (юніор)','ARJ',10,0.45),('Головний конструктор','GK',8,0.25),('Архітектор (сеньйор)','ARS',5,0.15),('Керівник проекту','PM',4,0.1),('ГІП','GIP',4,0.05)),
  log_rows AS (  -- по два записи на тиждень (вт і чт; останній тиждень — вт і ср, бо 03.12 ще триває)
    SELECT s.project_id, s.st, s.week_start, m.role, m.pfx, m.cnt,
           (s.week_start + CASE WHEN d.k=1 THEN 1 ELSE CASE WHEN s.n=5 THEN 2 ELSE 3 END END) AS dt,
           round(s.h*m.share)/2.0 AS hrs
      FROM stage_h s CROSS JOIN mix m CROSS JOIN (VALUES (1),(2)) d(k)
     WHERE s.h > 0)
SELECT '00000000-0000-4000-8000-000000000001', w.project_id, w.week_start, 'demo_wd13_' || w.project_id || '_' || to_char(w.week_start, 'YYYYMMDD'),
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
 WHERE NOT EXISTS (SELECT 1 FROM public.wr_weekly_snapshots s WHERE s.company_id='00000000-0000-4000-8000-000000000001' AND s.project_id=w.project_id AND s.week_start=w.week_start);


DO $rehearsal$
DECLARE r jsonb;
BEGIN
  SELECT jsonb_build_object(
    'time_log_wd13_rows', (SELECT count(*) FROM public.time_log WHERE source='demo_wd13'),
    'time_log_wd13_hours', (SELECT round(sum("години"),1) FROM public.time_log WHERE source='demo_wd13'),
    'snapshots_wd13', (SELECT count(*) FROM public.wr_weekly_snapshots WHERE session_id LIKE 'demo_wd13_%'),
    'money_wd13', (SELECT jsonb_object_agg("тип", n) FROM (SELECT "тип", count(*) n FROM public.money_log WHERE source='demo_wd13' GROUP BY 1) t),
    'performers_distinct_all', (SELECT count(DISTINCT performer_code) FROM public.time_log WHERE "статус"='confirmed'),
    'performers_null_codes', (SELECT count(*) FROM public.time_log WHERE performer_code IS NULL OR performer_code LIKE 'UNK%'),
    'workload_fact_hours', (SELECT round(sum(actual_hours),1) FROM public.project_metrics WHERE company_id='00000000-0000-4000-8000-000000000001'),
    'workload_forecast_hours', (SELECT sum(etc_forecast_total_hours) FROM public.project_metrics WHERE company_id='00000000-0000-4000-8000-000000000001'),
    'plan_year_hours', (SELECT value FROM public.company_thresholds WHERE company_id='00000000-0000-4000-8000-000000000001' AND key='plan_year_hours'),
    'status_by_project', (SELECT jsonb_object_agg(e->>'project_id', e->>'status') FROM jsonb_array_elements(public.archi_project_signals('00000000-0000-4000-8000-000000000001'::uuid, date '2026-12-03')) e),
    'signals_by_project', (SELECT jsonb_object_agg(e->>'project_id', (SELECT coalesce(jsonb_agg(s->>'code'), '[]'::jsonb) FROM jsonb_array_elements(e->'signals') s)) FROM jsonb_array_elements(public.archi_project_signals('00000000-0000-4000-8000-000000000001'::uuid, date '2026-12-03')) e),
    'metrics', (SELECT jsonb_agg(jsonb_build_object('p', project_id, 'ac', actual_hours, 'etc', etc_forecast_total_hours, 'acts', acts_amount, 'received', money_received, 'rent_f', profitability_forecast_pct, 'rent_p', profitability_plan_pct) ORDER BY project_id) FROM public.project_metrics WHERE company_id='00000000-0000-4000-8000-000000000001')
  ) INTO r;
  RAISE EXCEPTION 'WD13_REHEARSAL_OK_ROLLED_BACK %', r::text;
END
$rehearsal$;
