-- W15.4 / M3 (власник 04.12.2026, «так, роби міграцію»; знахідка: на екрані брифінгу план 1 188 081, прогноз 561 787, різниця −626 293, а 561 787 − 1 188 081 = −626 294): archi_brief_extras.pf.profit_diff = round(прогноз) − round(план), тобто різниця дорівнює різниці показаних чисел (п. 15: порівняння по округленому значенню, як на екрані; FORMULAS P-05). Решта функції без змін. Відкат: …_rollback.sql.
CREATE OR REPLACE FUNCTION public.archi_brief_extras(p_company uuid, p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'::text))::date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
WITH pm AS (
  SELECT m.* FROM project_metrics m WHERE m.company_id = p_company AND COALESCE(m.contract_type, 'stages') = 'stages'
), fc AS (
  SELECT *, round(profit_forecast - profit_plan) AS d FROM pm WHERE profit_forecast IS NOT NULL
), ag AS (
  SELECT count(*) n, sum(profit_plan) pp, sum(profit_forecast) pf, sum(contract_amount) c,
         count(*) FILTER (WHERE d < 0) bn, sum(d) FILTER (WHERE d < 0) bs,
         count(*) FILTER (WHERE d >= 0) an, sum(d) FILTER (WHERE d >= 0) asum
  FROM fc
), th AS (
  SELECT archi_threshold(p_company, 'plan_year_profit') py, archi_threshold(p_company, 'plan_year_contract') pc,
         archi_threshold(p_company, 'plan_year_rent_pct') pr
), lw AS (
  SELECT (date_trunc('week', p_asof)::date - 7) AS ws
), last_snap AS (
  SELECT DISTINCT ON (s.project_id) s.project_id, s.week_start
  FROM wr_weekly_snapshots s JOIN pm ON pm.project_id = s.project_id
  ORDER BY s.project_id, s.week_start DESC
), grp AS (
  SELECT week_start, jsonb_agg(project_id ORDER BY project_id) ps FROM last_snap GROUP BY week_start
), p10 AS (
  SELECT DISTINCT ON (w.project_id) w.project_id, w.week_start, w.prev_week, w.d_ready_pp, w.hours, w.idx, w.cost_uah,
         w.budget_uah, w.owner_money_uah, w.customer_money_uah, w.regress_pp
  FROM archi_weekly_progress w JOIN pm ON pm.project_id = w.project_id
  ORDER BY w.project_id, w.week_start DESC
)
SELECT jsonb_build_object(
  'pf', (SELECT jsonb_build_object(
      'projects_with_forecast', ag.n,
      'profit_plan', round(ag.pp), 'profit_forecast', round(ag.pf), 'profit_diff', round(ag.pf) - round(ag.pp),
      'below', jsonb_build_object('n', ag.bn, 'sum', COALESCE(ag.bs, 0)),
      'above', jsonb_build_object('n', ag.an, 'sum', COALESCE(ag.asum, 0)),
      'no_forecast', COALESCE((SELECT jsonb_agg(project_id ORDER BY project_id) FROM pm WHERE profit_forecast IS NULL), '[]'::jsonb),
      'rent_contract', jsonb_build_object('plan_pct', round(ag.pp / NULLIF(ag.c, 0) * 100, 1), 'forecast_pct', round(ag.pf / NULLIF(ag.c, 0) * 100, 1),
          'target_pct', round(th.py / NULLIF(th.pc, 0) * 100, 1),
          'diff_pp', round((ag.pf - ag.pp) / NULLIF(ag.c, 0) * 100, 1),
          'diff_target_pp', round(ag.pf / NULLIF(ag.c, 0) * 100 - th.py / NULLIF(th.pc, 0) * 100, 1)),
      'rent_cost', jsonb_build_object('plan_pct', round(ag.pp / NULLIF(ag.c - ag.pp, 0) * 100, 1), 'forecast_pct', round(ag.pf / NULLIF(ag.c - ag.pf, 0) * 100, 1),
          'target_pct', th.pr,
          'diff_pp', round(ag.pf / NULLIF(ag.c - ag.pf, 0) * 100 - ag.pp / NULLIF(ag.c - ag.pp, 0) * 100, 1),
          'diff_target_pp', round(ag.pf / NULLIF(ag.c - ag.pf, 0) * 100 - th.pr, 1)))
    FROM ag, th),
  'report_dates', jsonb_build_object(
      'groups', COALESCE((SELECT jsonb_agg(jsonb_build_object('week_start', week_start, 'projects', ps) ORDER BY week_start) FROM grp), '[]'::jsonb),
      'none', COALESCE((SELECT jsonb_agg(project_id ORDER BY project_id) FROM pm WHERE project_id NOT IN (SELECT project_id FROM last_snap)), '[]'::jsonb),
      'last_closed_week', (SELECT jsonb_build_object('start', lw.ws, 'end', lw.ws + 6,
          'reported', (SELECT count(*) FROM last_snap WHERE week_start = lw.ws), 'total', (SELECT count(*) FROM pm)) FROM lw)),
  'p10', COALESCE((SELECT jsonb_object_agg(project_id, to_jsonb(p10) - 'project_id') FROM p10), '{}'::jsonb)
);
$function$;
