-- WD.13 · SELECT-перевірка (ТІЛЬКИ ЧИТАННЯ): моделює результат пакета B без запису. Ті самі CTE, що в пакеті B (генерується scripts/gen_wd13_sql.py).
-- Виводить один рядок на проєкт: години, які буде додано, нові AC/EAC, приріст E-02 за останній тиждень і витрати за rates (по ролях), індекс P-10.
WITH inp(project_id, rp, rr, rep, mh, me, ex, no_r, pa, pd, dl, blk, pl, pr, hp, pc, items, fix) AS (VALUES
  ('DEMO-01',ARRAY[100,100,100,100,100]::int[],ARRAY[63,65,68,70,80]::int[],100,ARRAY[0.8,0.8,0.8,0.8,0.8]::numeric[],0.8,ARRAY[0,0,0,0,0]::numeric[],0,9,8,'{"Р":"2026-12-18"}'::jsonb,'{"types":[]}'::jsonb,'1) Закрити розділ ОВіК після виходу субпідрядника; 2) Продовжити стадію Р','Невелика затримка погодження з замовником, на терміни не впливає. Субпідрядник по ОВіК не починає роботу, чекає аванс.','Потрібен аванс субпідряднику по ОВіК','Стадія П закрита, акт підписано, стадія Р іде за планом.','[{"status":"done","item_number":1},{"status":"done","item_number":2}]',NULL::jsonb),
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
  mix(role, pfx, cnt, share) AS (VALUES ('Архітектор (юніор)','ARJ',14,0.45),('Головний конструктор','GK',5,0.25),('Архітектор (сеньйор)','ARS',8,0.15),('Керівник проекту','PM',1,0.1),('ГІП','GIP',3,0.05)),
  log_rows AS (  -- по два записи на тиждень (вт і чт; останній тиждень — вт і ср, бо 03.12 ще триває)
    SELECT s.project_id, s.st, s.week_start, m.role, m.pfx, m.cnt,
           (s.week_start + CASE WHEN d.k=1 THEN 1 ELSE CASE WHEN s.n=5 THEN 2 ELSE 3 END END) AS dt,
           round(s.h*m.share)/2.0 AS hrs
      FROM stage_h s CROSS JOIN mix m CROSS JOIN (VALUES (1),(2)) d(k)
     WHERE s.h > 0),
  rt AS (SELECT posada, razom_grn_god FROM public.rates WHERE company_id='00000000-0000-4000-8000-000000000001'),
  hrs AS (SELECT l.project_id, l.dt, l.st, l.role, l.hrs, l.hrs*r.razom_grn_god AS cost FROM log_rows l JOIN rt r ON r.posada=l.role WHERE l.hrs>0),
  e02 AS (  -- E-02 по тижнях: Σ(готовність стадії x планові години) / Σ планових годин (МБР 100%)
    SELECT w.project_id, w.n, w.week_start,
           (p.a_mbr*100 + p.a_ep*w.r_ep + p.a_p*w.r_p + p.a_r*w.r_r)/(p.a_mbr+p.a_ep+p.a_p+p.a_r) AS e
      FROM wk w JOIN (SELECT project_id, (planned_hours_by_stage->>'МБР')::numeric a_mbr, a_ep, a_p, a_r FROM public.project_metrics JOIN plh USING (project_id) WHERE company_id='00000000-0000-4000-8000-000000000001') p USING (project_id))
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
  FROM inp i JOIN public.project_metrics pm ON pm.project_id=i.project_id AND pm.company_id='00000000-0000-4000-8000-000000000001'
 ORDER BY 1;
