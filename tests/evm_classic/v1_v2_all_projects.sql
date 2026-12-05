-- V1 (незалежний розрахунок із сирих таблиць) + V2 (тотожності) по ВСІХ проєктах зі стадіями. Лише SELECT.
-- Критерій: усі колонки d_* = false у кожному рядку. Статусна дата — D7: остання завершена неділя (Europe/Kyiv), рішення власника 05.12.2026.
-- d_ev: EV з функції проти розрахунку з evm_packages + evm_package_done (остання подія done/cancelled ≤ t).
WITH t AS (SELECT (((now() AT TIME ZONE 'Europe/Kyiv')::date - 1) - extract(dow FROM (((now() AT TIME ZONE 'Europe/Kyiv')::date - 1)))::int) d),
f AS (SELECT * FROM public.evm_classic_at(NULL::uuid, NULL, (SELECT d FROM t))),
ind AS (
  SELECT m.company_id, m.project_id,
    (SELECT sum(budget_uah) FROM evm_packages p WHERE p.company_id=m.company_id AND p.project_id=m.project_id
       AND baseline_no=(SELECT max(baseline_no) FROM evm_packages q WHERE q.company_id=m.company_id AND q.project_id=m.project_id)) bac,
    (SELECT sum(budget_uah) FROM evm_packages p WHERE p.company_id=m.company_id AND p.project_id=m.project_id AND planned_finish<=(SELECT d FROM t)
       AND baseline_no=(SELECT max(baseline_no) FROM evm_packages q WHERE q.company_id=m.company_id AND q.project_id=m.project_id)) pv,
    COALESCE((SELECT sum(p.budget_uah) FROM evm_packages p WHERE p.company_id=m.company_id AND p.project_id=m.project_id
       AND p.baseline_no=(SELECT max(baseline_no) FROM evm_packages q WHERE q.company_id=m.company_id AND q.project_id=m.project_id)
       AND (SELECT x.event FROM evm_package_done x WHERE x.package_id=p.id AND x.event IN ('done','cancelled') AND x.event_date<=(SELECT d FROM t) ORDER BY x.event_date DESC, x.id DESC LIMIT 1)='done'),0) ev,
    COALESCE((SELECT sum(tl."години"*COALESCE(r.razom_grn_god,m.real_rate_team_hour)) FROM time_log tl
       LEFT JOIN rates r ON r.posada=tl."виконавець" AND r.company_id=tl.company_id
       WHERE tl.company_id=m.company_id AND tl.project_id=m.project_id AND tl."статус"='confirmed' AND tl."стадія" IN ('МБР','ЕП','П','Р') AND tl."дата"<=(SELECT d FROM t)),0)
    + COALESCE((SELECT sum("сума") FROM money_log mo WHERE mo.company_id=m.company_id AND mo.project_id=m.project_id
       AND mo."статус"='confirmed' AND mo."тип"='оплата_субпідряднику' AND mo."дата"<=(SELECT d FROM t)),0) ac
  FROM project_metrics m WHERE COALESCE(contract_type,'stages')='stages')
SELECT f.company_id, f.project_id, f.has_baseline,
  (f.bac IS DISTINCT FROM i.bac) d_bac,
  (f.has_baseline AND f.pv IS DISTINCT FROM COALESCE(i.pv,0)) d_pv,
  (f.has_baseline AND f.ac IS DISTINCT FROM i.ac) d_ac,
  (f.has_baseline AND f.ev IS DISTINCT FROM i.ev) d_ev,
  (f.has_baseline AND f.cv IS DISTINCT FROM f.ev-f.ac) d_cv,
  (f.has_baseline AND f.sv IS DISTINCT FROM f.ev-f.pv) d_sv,
  (f.cpi IS DISTINCT FROM f.ev/NULLIF(f.ac,0)) d_cpi,
  (f.spi IS DISTINCT FROM f.ev/NULLIF(f.pv,0)) d_spi,
  (f.etc IS DISTINCT FROM f.eac-f.ac) d_etc,
  (f.vac IS DISTINCT FROM f.bac-f.eac) d_vac,
  (f.has_baseline AND (f.ev<0 OR f.ev>f.bac OR f.pv>f.bac)) d_range
FROM f JOIN ind i USING (company_id, project_id) ORDER BY 1,2;
