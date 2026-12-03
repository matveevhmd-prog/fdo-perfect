-- W15.4 / M0: знімок живих функцій брифінгу ПЕРЕД змінами M1–M6 (джерело відкату). Знято з pg_get_functiondef 03.12.2026 (live SQL).
-- Не застосовувати без потреби відкату: застосування перезаписує функції станом на 03.12.2026.
-- Не включено: archi_morning_brief_pre_b28 / _pre_v3 / _pre_v4 / _pre_v5 — архівні копії без споживачів; їхні версії є в sql/ (v3, v4, v5) і в історії git.

-- archi_morning_brief_core
CREATE OR REPLACE FUNCTION public.archi_morning_brief_core(p_company uuid, p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'::text))::date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
WITH pm AS (
  SELECT project_id FROM project_metrics WHERE company_id = p_company AND COALESCE(contract_type, 'stages') = 'stages'
), r AS (
  SELECT t.* FROM archi_report_today t JOIN pm USING (project_id) WHERE t.company_id = p_company
), snap AS (
  SELECT DISTINCT ON (s.project_id) s.project_id, s.week_start, s."блокер" AS bl, s.problems, NULLIF(trim(s.help_needed), '') AS help
    FROM wr_weekly_snapshots s JOIN pm USING (project_id) WHERE s.company_id = p_company
   ORDER BY s.project_id, s.week_start DESC
), st AS (
  SELECT unnest(ARRAY['МБР', 'ЕП', 'П', 'Р']) AS stage
), h AS (
  SELECT s.project_id, st.stage, s.week_start, (s."готовність_pct"->>st.stage)::numeric AS rdy
    FROM wr_weekly_snapshots s JOIN pm ON pm.project_id = s.project_id CROSS JOIN st
   WHERE s.company_id = p_company AND s."готовність_pct" ? st.stage
), f AS (
  SELECT project_id, stage, min(week_start) FILTER (WHERE rdy >= 100) AS first_100_week FROM h GROUP BY project_id, stage
), l AS (
  SELECT DISTINCT ON (project_id, stage) project_id, stage, rdy AS ready_now FROM h ORDER BY project_id, stage, week_start DESC
), rv AS (
  SELECT f.project_id, f.stage, f.first_100_week, l.ready_now,
         (SELECT min(h2.week_start) FROM h h2 WHERE h2.project_id = f.project_id AND h2.stage = f.stage AND h2.week_start > f.first_100_week AND h2.rdy < 100) AS return_week
    FROM f JOIN l ON l.project_id = f.project_id AND l.stage = f.stage
   WHERE f.first_100_week IS NOT NULL AND l.ready_now < 100
     AND NOT EXISTS (SELECT 1 FROM money_log ml WHERE ml.company_id = p_company AND ml.project_id = f.project_id
                      AND ml."стадія" = f.stage AND ml."тип" = 'акт_підписаний' AND ml."статус" = 'confirmed')
), rw AS (
  SELECT rv.project_id, rv.stage, rv.first_100_week, rv.return_week, rv.ready_now,
         COALESCE((SELECT sum(t."години") FROM time_log t WHERE t.company_id = p_company AND t.project_id = rv.project_id
                    AND t."стадія" = rv.stage AND t."статус" = 'confirmed' AND t."дата" >= rv.return_week), 0) AS hours_after,
         m.real_rate_team_hour AS rate,
         CASE WHEN EXISTS (SELECT 1 FROM contract_addenda a WHERE a.company_id = p_company AND a.project_id = rv.project_id AND a.status IN ('підписана', 'signed'))
              THEN 'customer' ELSE 'undetermined' END AS payer
    FROM rv JOIN project_metrics m ON m.company_id = p_company AND m.project_id = rv.project_id
   WHERE rv.return_week IS NOT NULL
), cand AS (
  SELECT s.project_id, 'blocker'::text AS kind, (100 + GREATEST(p_asof - (s.bl->>'since')::date, 0))::numeric AS score,
         jsonb_build_object('days', p_asof - (s.bl->>'since')::date, 'since', s.bl->>'since', 'types', s.bl->'types', 'need', s.bl->>'need') AS facts
    FROM snap s
   WHERE jsonb_typeof(s.bl->'types') = 'array' AND jsonb_array_length(s.bl->'types') > 0 AND s.bl->>'since' IS NOT NULL
  UNION ALL
  SELECT ps.project_id, 'act_due', (90 - (ps."дата_план" - p_asof))::numeric,
         jsonb_build_object('stage', ps."стадія", 'date', ps."дата_план", 'days_to', ps."дата_план" - p_asof, 'amount', ps."сума_план", 'probability', ps."ймовірність_план")
         || CASE WHEN ps."дата_план" < p_asof THEN jsonb_build_object('comment', 'протермінований акт, є ризик касового розриву') ELSE '{}'::jsonb END
    FROM payment_schedule ps JOIN pm USING (project_id)
   WHERE ps.company_id = p_company AND ps."подія" = 'акт' AND ps."дата_план" <= p_asof + 7
     AND NOT EXISTS (SELECT 1 FROM money_log ml WHERE ml.company_id = p_company AND ml.project_id = ps.project_id
                      AND ml."стадія" = ps."стадія" AND ml."тип" = 'акт_підписаний' AND ml."статус" = 'confirmed')
  UNION ALL
  SELECT ps.project_id, 'doc_deadline', (75 - (ps."дата_план" - p_asof))::numeric,
         jsonb_build_object('stage', ps."стадія", 'date', ps."дата_план", 'days_to', ps."дата_план" - p_asof, 'probability', ps."ймовірність_план")
    FROM payment_schedule ps JOIN pm USING (project_id)
   WHERE ps.company_id = p_company AND ps."подія" = 'документація' AND ps."дата_план" BETWEEN p_asof AND p_asof + 7
  UNION ALL
  SELECT m.project_id, 'meeting_due', (65 - (m."дедлайн" - p_asof))::numeric,
         jsonb_build_object('action', m."рішення_дія", 'owner', m."відповідальний", 'deadline', m."дедлайн", 'days_to', m."дедлайн" - p_asof)
    FROM meeting_log m JOIN pm USING (project_id)
   WHERE m.company_id = p_company AND m."дедлайн" BETWEEN p_asof - 14 AND p_asof + 2
  UNION ALL
  SELECT s.project_id, 'sub_blocked', 120::numeric,
         jsonb_build_object('week_start', s.week_start, 'quote', left(s.problems, 240),
           'case', CASE WHEN s.problems ~* '(підрядн|субпідрядн)[^.;\n]{0,80}(не\s+почин|чека[єе]\s+аванс|аванс)' THEN 'wait_advance' ELSE 'unpaid_no_delivery' END)
    FROM snap s
   WHERE s.problems ~* '(підрядн|субпідрядн)[^.;\n]{0,80}(не\s+почин|чека[єе]\s+аванс|аванс)'
      OR s.problems ~* '(підрядн|субпідрядн)[^.;\n]{0,80}(не\s+отрима[вл]|не\s+оплач|не\s+віддає|не\s+віддав)'
  UNION ALL
  SELECT s.project_id, 'pm_escalation', 125::numeric,
         jsonb_build_object('week_start', s.week_start, 'quote', left(s.help, 240))
    FROM snap s WHERE s.help IS NOT NULL
     AND s.help !~* '^\s*(не\s+потрібн\w*|не\s+треба|немає|нема|ні|відсутн\w*|без\s+допомоги|[-–—]+)\s*[.!]?\s*$'
  UNION ALL
  SELECT m.project_id, 'client_unpaid', (60 + round((m.actual_cost - m.money_received) / m.contract_amount * 100))::numeric,
         jsonb_build_object('unpaid', round(m.actual_cost - m.money_received), 'pct_contract', round((m.actual_cost - m.money_received) / m.contract_amount * 100),
                            'executed', round(m.actual_cost), 'received', round(m.money_received), 'contract', round(m.contract_amount))
    FROM project_metrics m JOIN pm USING (project_id)
   WHERE m.company_id = p_company AND m.contract_amount > 0
     AND (m.actual_cost - m.money_received) / m.contract_amount >= COALESCE((archi_rules(p_company)->>'unpaid_yellow')::numeric, 0.1)
  UNION ALL
  SELECT r.project_id, 'etc_red', (70 + COALESCE(r.etc_gap_pct_bac, 0))::numeric,
         jsonb_build_object('gap_hours', r.etc_gap_hours, 'gap_pct_bac', r.etc_gap_pct_bac, 'etc_fact', r.etc_fact_hours, 'etc_forecast', r.etc_forecast_hours)
    FROM r WHERE r.etc_gap_signal = 'red'
  UNION ALL
  SELECT r.project_id, 'rent_below', (55 + (r.rent_plan_pct - r.rent_forecast_pct))::numeric,
         jsonb_build_object('plan_pct', r.rent_plan_pct, 'forecast_pct', r.rent_forecast_pct)
    FROM r WHERE r.rent_forecast_pct IS NOT NULL AND r.rent_plan_pct IS NOT NULL AND r.rent_forecast_pct < r.rent_plan_pct
  UNION ALL
  SELECT r.project_id, 'no_forecast', 50::numeric, '{}'::jsonb FROM r WHERE r.rent_forecast_pct IS NULL
  UNION ALL
  SELECT pm.project_id, 'no_report', 60::numeric, jsonb_build_object('week_start', (date_trunc('week', p_asof) - interval '7 days')::date)
    FROM pm
   WHERE NOT EXISTS (SELECT 1 FROM wr_weekly_snapshots s WHERE s.company_id = p_company AND s.project_id = pm.project_id
                       AND s.week_start = (date_trunc('week', p_asof) - interval '7 days')::date)
  UNION ALL
  SELECT w.project_id, 'rework', 150::numeric,
         jsonb_build_object('stage', w.stage, 'ready_before', 100, 'ready_now', w.ready_now, 'hours_after', round(w.hours_after, 1),
                            'cost_uah', round(w.hours_after * w.rate), 'payer', w.payer)
    FROM rw w
), cand_adv0 AS (
  SELECT c.*, CASE kind
                         WHEN 'blocker' THEN CASE WHEN facts->'types' ? 'замовник' THEN jsonb_build_object('to_role','Власник','mode','дзвінок замовнику','purpose','blocker_customer','action_type','call')
                                                  WHEN facts->'types' ? 'гроші' THEN jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','blocker_money','action_type','propose','proposal',true)
                                                  ELSE jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','blocker_people','action_type','propose') END
                         WHEN 'sub_blocked' THEN jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','sub_payment','action_type','command','proposal',true)
                         WHEN 'act_due' THEN CASE WHEN (facts->>'days_to')::int < 0 THEN jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','act_overdue','action_type','command')
                                                  ELSE jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','act_soon','action_type','command') END
                         WHEN 'doc_deadline' THEN jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','doc_deadline','action_type','command')
                         WHEN 'meeting_due' THEN jsonb_build_object('to_role','Відповідальний з наради','mode','повідомлення','purpose','meeting_action','action_type','command')
                         WHEN 'etc_red' THEN jsonb_build_object('to_role','ПМ проєкту','mode','нарада 1×1','purpose','etc_over','action_type','propose')
                         WHEN 'rent_below' THEN jsonb_build_object('to_role','ПМ проєкту','mode','нарада 1×1','purpose','rent_below_plan','action_type','propose')
                         WHEN 'no_forecast' THEN jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','forecast_missing','action_type','command')
                         WHEN 'no_report' THEN jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','report_missing','action_type','command')
                         WHEN 'pm_escalation' THEN jsonb_build_object('to_role','Власник','mode','розмова з ПМ','purpose','pm_escalation','action_type','call')
                         WHEN 'rework' THEN jsonb_build_object('to_role','ПМ проєкту','mode','нарада 1×1','purpose','rework','action_type','propose','proposal',true)
                         WHEN 'client_unpaid' THEN jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','client_unpaid','action_type','command')
                       END AS advice FROM cand c
), cand_adv AS (
  SELECT c.*, COALESCE(
    CASE WHEN c.kind = 'blocker' THEN (
      SELECT NULLIF(jsonb_agg(a ORDER BY o), '[]'::jsonb) FROM (
        SELECT 1 AS o, jsonb_build_object('to_role','Власник','to_roles',jsonb_build_array('Власник'),'mode','дзвінок замовнику','purpose','blocker_customer','action_type','call','block_type','замовник') AS a WHERE c.facts->'types' ? 'замовник'
        UNION ALL SELECT 2, jsonb_build_object('to_role','ПМ проєкту','to_roles',jsonb_build_array('ПМ проєкту'),'mode','повідомлення','purpose','blocker_money','action_type','propose','proposal',true,'block_type','гроші') WHERE c.facts->'types' ? 'гроші'
        UNION ALL SELECT 3, jsonb_build_object('to_role','ПМ проєкту','to_roles',jsonb_build_array('ПМ проєкту','ГАП','Головний конструктор'),'mode','повідомлення','purpose','blocker_people','action_type','propose','block_type','люди') WHERE c.facts->'types' ? 'люди'
      ) q) END,
    CASE WHEN c.kind = 'rework' THEN jsonb_build_array(c.advice || jsonb_build_object('to_roles', jsonb_build_array('ПМ проєкту','Комерційний директор'))) END,
    CASE WHEN c.kind = 'rent_below' THEN jsonb_build_array(c.advice || jsonb_build_object('to_roles', jsonb_build_array('ПМ проєкту','Комерційний директор'))) END,
    jsonb_build_array(c.advice || jsonb_build_object('to_roles', jsonb_build_array(c.advice->>'to_role')))
  ) AS advices FROM cand_adv0 c
), ranked AS (
  SELECT c.*, row_number() OVER (PARTITION BY project_id ORDER BY score DESC) AS rp FROM cand_adv c
), best AS (
  SELECT * FROM ranked WHERE rp = 1
), pl AS (
  SELECT m.project_id, round(m.profit_forecast - m.profit_plan) AS profit_diff
    FROM project_metrics m JOIN pm ON pm.project_id = m.project_id WHERE m.company_id = p_company
), ranked_a AS (
  SELECT c.*, pl.profit_diff,
         row_number() OVER (PARTITION BY c.project_id
                            ORDER BY CASE WHEN c.kind = 'rent_below' AND COALESCE(pl.profit_diff, 0) < 0 THEN 140 ELSE c.score END DESC) AS rp
    FROM cand_adv c LEFT JOIN pl ON pl.project_id = c.project_id
   WHERE c.kind <> 'no_report' AND NOT (c.kind = 'act_due' AND (c.facts->>'days_to')::int < 0)
), top AS (
  SELECT * FROM ranked_a WHERE rp <= 2
), ga AS (
  SELECT count(*) AS cnt, COALESCE(sum((c.facts->>'amount')::numeric), 0) AS total_amount,
         jsonb_agg(jsonb_build_object('project_id', c.project_id, 'stage', c.facts->>'stage', 'amount', (c.facts->>'amount')::numeric,
                   'days_over', -(c.facts->>'days_to')::int, 'probability', c.facts->>'probability')
                   ORDER BY (c.facts->>'days_to')::int, c.project_id) AS items
    FROM cand c WHERE c.kind = 'act_due' AND (c.facts->>'days_to')::int < 0
), gr AS (
  SELECT count(*) AS cnt, min(c.facts->>'week_start') AS week_start,
         jsonb_agg(jsonb_build_object('project_id', c.project_id) ORDER BY c.project_id) AS items
    FROM cand c WHERE c.kind = 'no_report'
), dr AS (
  SELECT m.project_id,
         jsonb_build_array(
           jsonb_build_object('id', 'S-03', 'label', 'Прибуток, грн', 'plan', round(m.profit_plan),
             'fact', CASE WHEN m.money_received > 0 THEN round(m.acts_amount - m.actual_cost) END,
             'forecast', round(m.profit_forecast), 'diff', round(m.profit_forecast - m.profit_plan),
             'color', CASE WHEN m.profit_forecast IS NULL OR round(m.profit_forecast - m.profit_plan) < 0 THEN 'red' ELSE 'green' END),
           jsonb_build_object('id', 'S-04', 'label', 'ETC, год', 'plan', x.etc_plan_hours, 'fact', x.etc_fact_hours,
             'forecast', x.etc_forecast_hours, 'diff', round(x.etc_fact_hours - x.etc_forecast_hours, 1),
             'color', CASE WHEN x.etc_forecast_hours IS NULL OR round(x.etc_fact_hours - x.etc_forecast_hours, 1) < 0 THEN 'red' ELSE 'green' END)
         ) AS rows
    FROM project_metrics m JOIN pm ON pm.project_id = m.project_id LEFT JOIN r x ON x.project_id = m.project_id
   WHERE m.company_id = p_company
)
, ov AS (
  SELECT x.project_id, x.profit_diff, x.overdue_n, x.overdue_days, x.flags,
         CASE WHEN x.no_fc AND x.profit_diff IS NULL AND x.overdue_n = 0 AND cardinality(x.flags) = 0 THEN 'no_forecast'
              WHEN (x.profit_diff < 0) OR x.overdue_n > 0 OR cardinality(x.flags) > 0 THEN 'deviation'
              ELSE 'in_plan' END AS grp
    FROM (
      SELECT m.project_id, (m.profitability_forecast_pct IS NULL) AS no_fc,
             round(m.profit_forecast - m.profit_plan) AS profit_diff,
             (SELECT count(*) FROM cand c WHERE c.project_id = m.project_id AND c.kind = 'act_due' AND (c.facts->>'days_to')::int < 0)::int AS overdue_n,
             (SELECT max(-(c.facts->>'days_to')::int) FROM cand c WHERE c.project_id = m.project_id AND c.kind = 'act_due' AND (c.facts->>'days_to')::int < 0) AS overdue_days,
             (COALESCE((SELECT array_agg(DISTINCT c.kind ORDER BY c.kind) FROM cand c WHERE c.project_id = m.project_id AND c.kind IN ('blocker', 'sub_blocked', 'etc_red', 'rent_below', 'client_unpaid')), ARRAY[]::text[])
              || CASE WHEN EXISTS (SELECT 1 FROM rw WHERE rw.project_id = m.project_id) THEN ARRAY['rework']::text[] ELSE ARRAY[]::text[] END) AS flags
        FROM project_metrics m JOIN pm ON pm.project_id = m.project_id
       WHERE m.company_id = p_company
    ) x
)
SELECT jsonb_build_object(
  'company_id', p_company,
  'as_of', p_asof,
  'data_updated_at', (SELECT max(data_updated_at) FROM r),
  'projects_total', (SELECT count(*) FROM pm),
  'portfolio', jsonb_build_object(
    'blocked', (SELECT count(DISTINCT project_id) FROM cand WHERE kind = 'blocker'),
    'sub_blocked', (SELECT count(DISTINCT project_id) FROM cand WHERE kind = 'sub_blocked'),
    'acts_overdue', (SELECT count(*) FROM cand WHERE kind = 'act_due' AND (facts->>'days_to')::int < 0),
    'acts_soon', (SELECT count(*) FROM cand WHERE kind = 'act_due' AND (facts->>'days_to')::int >= 0),
    'etc_red', (SELECT count(DISTINCT project_id) FROM cand WHERE kind = 'etc_red'),
    'rent_below', (SELECT count(DISTINCT project_id) FROM cand WHERE kind = 'rent_below'),
    'no_forecast', (SELECT count(DISTINCT project_id) FROM cand WHERE kind = 'no_forecast'),
    'no_report', (SELECT count(DISTINCT project_id) FROM cand WHERE kind = 'no_report'),
    'pm_escalations', (SELECT count(DISTINCT project_id) FROM cand WHERE kind = 'pm_escalation'),
    'client_unpaid', (SELECT count(DISTINCT project_id) FROM cand WHERE kind = 'client_unpaid'),
    'rework', (SELECT count(*) FROM rw)),
  'candidates_total', (SELECT count(*) FROM cand),
  'actions', COALESCE((SELECT jsonb_agg(q.a ORDER BY q.rk) FROM (
      SELECT z.rn AS rk, jsonb_build_object('rank', z.rn, 'project_id', z.project_id, 'kind', z.kind, 'score', z.score, 'facts', z.facts,
                       'advice', z.advice, 'advices', z.advices) AS a
        FROM (SELECT t.*, row_number() OVER (ORDER BY (COALESCE(t.profit_diff, 0) < 0) DESC,
                                                       CASE WHEN COALESCE(t.profit_diff, 0) < 0 THEN t.profit_diff END ASC,
                                                       t.score DESC, t.project_id) AS rn FROM top t) z
      UNION ALL
      SELECT (SELECT count(*) FROM top) + 1, jsonb_build_object('rank', (SELECT count(*) FROM top) + 1, 'project_id', NULL::text, 'kind', 'acts_group', 'score', 0,
               'facts', jsonb_build_object('count', ga.cnt, 'total_amount', ga.total_amount, 'items', ga.items, 'comment', 'протермінований акт, є ризик касового розриву'),
               'advice', jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','acts_group','action_type','command'),
               'advices', jsonb_build_array(jsonb_build_object('to_role','ПМ проєкту','to_roles',jsonb_build_array('ПМ проєкту'),'mode','повідомлення','purpose','acts_group','action_type','command')))
        FROM ga WHERE ga.cnt > 0
      UNION ALL
      SELECT (SELECT count(*) FROM top) + 1 + (SELECT count(*) FROM ga WHERE ga.cnt > 0),
             jsonb_build_object('rank', (SELECT count(*) FROM top) + 1 + (SELECT count(*) FROM ga WHERE ga.cnt > 0), 'project_id', NULL::text, 'kind', 'reports_group', 'score', 0,
               'facts', jsonb_build_object('count', gr.cnt, 'week_start', gr.week_start, 'items', gr.items),
               'advice', jsonb_build_object('to_role','ПМ проєкту','mode','повідомлення','purpose','reports_group','action_type','command'),
               'advices', jsonb_build_array(jsonb_build_object('to_role','ПМ проєкту','to_roles',jsonb_build_array('ПМ проєкту'),'mode','повідомлення','purpose','reports_group','action_type','command')))
        FROM gr WHERE gr.cnt > 0
    ) q), '[]'::jsonb),
  'by_project', COALESCE((SELECT jsonb_agg(jsonb_build_object('project_id', pm.project_id, 'kind', b.kind, 'score', b.score, 'facts', b.facts, 'advice', b.advice, 'advices', b.advices,
                              'events', COALESCE((SELECT jsonb_agg(jsonb_build_object('kind', e.kind, 'score', e.score, 'facts', e.facts, 'advice', e.advice, 'advices', e.advices) ORDER BY e.score DESC, e.kind)
                                                    FROM cand_adv e WHERE e.project_id = pm.project_id), '[]'::jsonb)) ORDER BY b.score DESC NULLS LAST, pm.project_id)
                            FROM pm LEFT JOIN best b ON b.project_id = pm.project_id), '[]'::jsonb),
  'deviations', COALESCE((SELECT jsonb_agg(jsonb_build_object('project_id', o.project_id, 'group', o.grp, 'profit_diff', o.profit_diff, 'overdue_acts', o.overdue_n, 'overdue_days', o.overdue_days, 'flags', to_jsonb(o.flags),
                              'rows', COALESCE((SELECT d.rows FROM dr d WHERE d.project_id = o.project_id), '[]'::jsonb))
                           ORDER BY CASE o.grp WHEN 'deviation' THEN 0 WHEN 'in_plan' THEN 1 ELSE 2 END,
                                    (o.profit_diff < 0) DESC NULLS LAST,
                                    CASE WHEN o.profit_diff < 0 THEN o.profit_diff END ASC,
                                    o.overdue_days DESC NULLS LAST, o.project_id) FROM ov o), '[]'::jsonb),
  'rework', COALESCE((SELECT jsonb_agg(jsonb_build_object('project_id', w.project_id, 'stage', w.stage, 'first_100_week', w.first_100_week,
                       'return_week', w.return_week, 'ready_before', 100, 'ready_now', w.ready_now, 'hours_after', round(w.hours_after, 1),
                       'cost_uah', round(w.hours_after * w.rate), 'payer', w.payer, 'rate_basis', 'project_rate') ORDER BY w.project_id, w.stage) FROM rw w), '[]'::jsonb),
  'horizon_7d', COALESCE((SELECT jsonb_agg(jsonb_build_object('project_id', project_id, 'kind', kind, 'facts', facts) ORDER BY (facts->>'date'), project_id)
                           FROM cand WHERE kind IN ('act_due', 'doc_deadline') AND (facts->>'days_to')::int BETWEEN 0 AND 7), '[]'::jsonb))
$function$;

-- archi_brief_extras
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
      'profit_plan', round(ag.pp), 'profit_forecast', round(ag.pf), 'profit_diff', round(ag.pf - ag.pp),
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

-- archi_morning_brief
CREATE OR REPLACE FUNCTION public.archi_morning_brief(p_company uuid, p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'::text))::date)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
 SET search_path TO 'public'
AS $function$
  SELECT public.archi_morning_brief_core(p_company, p_asof) || public.archi_brief_extras(p_company, p_asof);
$function$;

-- archi_card_facts
CREATE OR REPLACE FUNCTION public.archi_card_facts(p_company uuid)
 RETURNS jsonb
 LANGUAGE sql
 STABLE
AS $function$
with last_snap as (
  select distinct on (project_id) project_id, "блокер" as b, nullif(trim(help_needed), '') as help
  from public.wr_weekly_snapshots
  where company_id = p_company
  order by project_id, week_start desc
),
base as (
  select m.project_id,
         m.contract_amount,
         case when m.etc_forecast_total_hours is not null then round(m.profit_forecast - m.profit_plan) end as profit_gap,
         (ls.b is not null and coalesce(jsonb_array_length(ls.b->'types'), 0) > 0) as blocked,
         case when ls.b is not null then ls.b->'types' else '[]'::jsonb end as btypes,
         ls.help,
         m.actual_cost - m.money_received as unpaid
  from public.project_metrics m
  left join last_snap ls on ls.project_id = m.project_id
  where m.company_id = p_company and m.contract_type is distinct from 'visit'
),
tot as (
  select coalesce(sum(-profit_gap) filter (where profit_gap < 0), 0) as neg_total,
         coalesce(sum(profit_gap) filter (where profit_gap > 0), 0) as pos_total,
         coalesce(sum(profit_gap), 0) as net_gap
  from base
),
rl as (
  select coalesce((public.archi_rules(p_company)->>'unpaid_yellow')::numeric, 0.1) as unpaid_yellow
),
brief as (
  select public.archi_morning_brief(p_company) as j
),
bp as (
  select e->>'project_id' as project_id, e->'advice' as advice, e->'advices' as advices
  from brief, jsonb_array_elements(brief.j->'by_project') e
),
proj as (
  select b.project_id,
         jsonb_build_object('profit_gap', b.profit_gap,
                            'gap_share_pct', case when b.profit_gap < 0 and t.neg_total > 0 then round(-b.profit_gap / t.neg_total * 100) end,
                            'route', (select case when jsonb_typeof(x.advice) = 'object' then jsonb_build_object(
                                        'type', x.advice->>'action_type',
                                        'to', case when x.advice->>'to_role' = 'Власник' then 'власник' else x.advice->>'to_role' end,
                                        'basis', x.advice->>'purpose') end
                                      from bp x where x.project_id = b.project_id),
                            'routes', (select (select jsonb_agg(jsonb_build_object(
                                        'type', a->>'action_type',
                                        'to', case when a->>'to_role' = 'Власник' then 'власник' else (select string_agg(r, ', ') from jsonb_array_elements_text(a->'to_roles') r) end,
                                        'basis', a->>'purpose',
                                        'reason', a->>'block_type') order by ord)
                                      from jsonb_array_elements(x.advices) with ordinality t(a, ord))
                                      from bp x where x.project_id = b.project_id and jsonb_typeof(x.advices) = 'array')) as f
  from base b, tot t
),
loss as (
  select jsonb_agg(jsonb_build_object('id', project_id, 'gap', profit_gap, 'share_pct', round(-profit_gap / (select neg_total from tot) * 100)) order by profit_gap) as top_loss
  from (select project_id, profit_gap from base where profit_gap < 0 order by profit_gap limit 3) x
),
gain as (
  select jsonb_build_object('id', project_id, 'gap', profit_gap) as top_gain
  from base where profit_gap > 0 order by profit_gap desc limit 1
),
blk as (
  select count(*) filter (where blocked) as cnt,
         coalesce(sum(contract_amount) filter (where blocked), 0) as contract_sum,
         count(*) filter (where blocked and btypes ? 'люди') as r_people,
         count(*) filter (where blocked and btypes ? 'гроші') as r_money,
         count(*) filter (where blocked and btypes ? 'замовник') as r_customer
  from base
)
select jsonb_build_object(
  'projects', (select jsonb_object_agg(project_id, f) from proj),
  'portfolio', jsonb_build_object(
    'neg_total', (select neg_total from tot),
    'pos_total', (select pos_total from tot),
    'net_gap', (select net_gap from tot),
    'top_loss', (select top_loss from loss),
    'top_gain', (select top_gain from gain),
    'blocked', (select jsonb_build_object('count', cnt, 'contract_sum', contract_sum,
                 'reasons', jsonb_build_object('люди', r_people, 'гроші', r_money, 'замовник', r_customer)) from blk)
  )
);
$function$;

-- archi_portfolio_cards
CREATE OR REPLACE FUNCTION public.archi_portfolio_cards(p_company uuid, p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'::text))::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $function$
DECLARE
  sig jsonb := public.archi_project_signals(p_company, p_asof);
  t_rent numeric := archi_threshold_req(p_company,'rent_drop_pp'); t_rent_red numeric := archi_threshold_req(p_company,'rent_drop_pp_red');
  t_pr_y numeric := archi_threshold_req(p_company,'profit_yellow_pct'); t_pr_r numeric := archi_threshold_req(p_company,'profit_red_pct');
  t_cpi_r numeric := archi_threshold_req(p_company,'cpi_red'); t_cpi_y numeric := archi_threshold_req(p_company,'cpi_yellow');
BEGIN
  RETURN (
  WITH s AS (
    SELECT e->>'project_id' AS project_id, e->>'status' AS status, (e->>'reds')::int AS reds, (e->>'yellows')::int AS yellows, e->'cls' AS cls,
           EXISTS (SELECT 1 FROM jsonb_array_elements(e->'signals') x WHERE (x->>'b')::boolean IS TRUE) AS blocked
    FROM jsonb_array_elements(sig) e
  ), m AS (
    SELECT m.project_id, m.profitability_plan_pct AS rp, m.profitability_forecast_pct AS rf, m.profit_plan AS pp, m.profit_forecast AS pf,
           m.actual_cost AS q, m.money_received AS p, m.etc_forecast_total_hours AS etcf, m.cpi_classic_evm AS cpi, m.hours_remaining AS hrem, m.stage_data
    FROM public.project_metrics m WHERE m.company_id = p_company AND COALESCE(m.contract_type,'') <> 'visit'
  ), st AS (
    SELECT m.project_id, bool_or((d.value->>'etc_plan_hours') IS NOT NULL) AS has_stg,
           SUM(CASE WHEN (d.value->>'etc_plan_hours') IS NOT NULL THEN (d.value->>'etc_plan_hours')::numeric - COALESCE((d.value->>'actual_hours_live')::numeric,0) END) AS etc_fact_all
    FROM m LEFT JOIN LATERAL jsonb_each(CASE WHEN jsonb_typeof(m.stage_data::jsonb)='object' THEN m.stage_data::jsonb ELSE '{}'::jsonb END) d ON d.key IN ('МБР','ЕП','П','Р')
    GROUP BY m.project_id
  ), r AS (
    SELECT m.project_id, s.status, s.reds, s.yellows, s.cls, s.blocked, (m.rf IS NULL) AS no_fc, m.rp, m.rf, m.pp, m.pf, m.q, m.p, m.etcf, m.cpi,
           CASE WHEN COALESCE(st.has_stg,false) THEN round(st.etc_fact_all,1) ELSE m.hrem END AS etc_plan
    FROM m JOIN s USING (project_id) LEFT JOIN st USING (project_id)
  ), h AS (
    SELECT COALESCE(avg(rf/100) FILTER (WHERE NOT no_fc),0) AS avg_rf, COALESCE(avg(COALESCE(rp,0)/100) FILTER (WHERE NOT no_fc),0) AS avg_rp,
           COALESCE(sum(COALESCE(pp,0)) FILTER (WHERE NOT no_fc),0) AS tot_pp, COALESCE(sum(COALESCE(pf,0)) FILTER (WHERE NOT no_fc),0) AS tot_pf,
           COALESCE(sum(GREATEST(COALESCE(q,0) - COALESCE(p,0), 0)),0) AS gap_sum,
           COALESCE(avg(COALESCE(etcf,0) - COALESCE(etc_plan,0)) FILTER (WHERE NOT no_fc),0) AS etc_avg,
           COALESCE(avg(cpi),0) AS cpi_avg, count(*) FILTER (WHERE no_fc) AS n_nofc
    FROM r
  ), gc AS (
    SELECT v.k, r.project_id,
           CASE WHEN v.k = 'evm' AND r.cpi IS NULL THEN NULL
                ELSE COALESCE(r.cls->>(CASE v.k WHEN 'volume' THEN 'received' WHEN 'evm' THEN 'cpi' ELSE v.k END), '') END AS c
    FROM r CROSS JOIN (VALUES ('rent'),('profit'),('volume'),('etc'),('evm')) v(k)
  ), g AS (
    SELECT k, jsonb_build_object(
             'critical',  COALESCE(jsonb_agg(project_id ORDER BY project_id) FILTER (WHERE c = 'red'), '[]'::jsonb),
             'attention', COALESCE(jsonb_agg(project_id ORDER BY project_id) FILTER (WHERE c = 'yellow'), '[]'::jsonb),
             'normal',    COALESCE(jsonb_agg(project_id ORDER BY project_id) FILTER (WHERE c IS NOT NULL AND c NOT IN ('red','yellow')), '[]'::jsonb)) AS j
    FROM gc GROUP BY k
  )
  SELECT jsonb_build_object(
    'counts', (SELECT jsonb_build_object('red', count(*) FILTER (WHERE status='red'), 'yellow', count(*) FILTER (WHERE status='yellow'), 'green', count(*) FILTER (WHERE status='green'), 'blocked', count(*) FILTER (WHERE blocked)) FROM r),
    'attention', COALESCE((SELECT jsonb_agg(jsonb_build_object('id',project_id,'status',status,'blocked',blocked,'reds',reds,'yellows',yellows) ORDER BY blocked DESC, reds DESC, yellows DESC, project_id) FROM r WHERE status <> 'green'), '[]'::jsonb),
    'groups', (SELECT jsonb_object_agg(k, j) FROM g),
    'hero', jsonb_build_object(
      'rent',   CASE WHEN h.avg_rf < 0 OR (h.avg_rp - h.avg_rf) * 100 > t_rent_red THEN 'red' WHEN (h.avg_rp - h.avg_rf) * 100 > t_rent THEN 'yellow' ELSE 'green' END,
      'profit', CASE WHEN h.tot_pf < 0 THEN 'red'
                     WHEN h.tot_pp <> 0 AND (h.tot_pp - h.tot_pf) / h.tot_pp * 100 > t_pr_r THEN 'red'
                     WHEN h.tot_pp <> 0 AND (h.tot_pp - h.tot_pf) / h.tot_pp * 100 > t_pr_y THEN 'yellow' ELSE 'green' END,
      'volume', CASE WHEN h.gap_sum > 0 THEN 'yellow' ELSE 'green' END,
      'etc',    CASE WHEN h.etc_avg > 0 THEN 'red' ELSE 'green' END,
      'evm',    CASE WHEN round(h.cpi_avg,2) < t_cpi_r THEN 'red' WHEN round(h.cpi_avg,2) < t_cpi_y THEN 'yellow' ELSE 'green' END),
    'hero_values', jsonb_build_object('rent_plan_avg_pct', round(h.avg_rp*100), 'rent_forecast_avg_pct', round(h.avg_rf*100), 'profit_plan', h.tot_pp, 'profit_forecast', h.tot_pf,
                   'volume_gap', h.gap_sum, 'etc_gap_avg', round(h.etc_avg,1), 'cpi_avg', round(h.cpi_avg,2), 'no_forecast', h.n_nofc))
  FROM h);
END $function$;
