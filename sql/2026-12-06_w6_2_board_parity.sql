-- W6.2 (06.12.2026, Штаб-3 · Вик-3.11): паритет погоджених дошок — «Тижневий графік» (E-01, E-02, H-01) і RACI (п. 53, демо п. 18).
-- Рішення власника в сесії: «так» на міграцію (06.12.2026). Відкат: sql/2026-12-06_w6_2_board_parity_rollback.sql.
-- Правила генерації демо-RACI: однакова розстановка (дошка Raci.dc.html, версія 28.11.2026) для DEMO-01…DEMO-10; source='demo'.
-- Споживачі miniapp_project: шлюз n8n demo-archi-miniapp-api (JSON як є), фронтенд miniapp/js/pages/project.js. Інших споживачів у БД немає.
-- RLS не вмикається (п. 28); нові таблиці — у SECURITY.md.

CREATE TABLE IF NOT EXISTS public.raci_project_roles (
  company_id uuid NOT NULL REFERENCES public.companies(company_id),
  project_id text NOT NULL,
  sort int NOT NULL,
  role text NOT NULL,
  source text NOT NULL DEFAULT 'demo',
  PRIMARY KEY (company_id, project_id, sort)
);
CREATE TABLE IF NOT EXISTS public.raci_matrix (
  company_id uuid NOT NULL REFERENCES public.companies(company_id),
  project_id text NOT NULL,
  sort int NOT NULL,
  activity text NOT NULL,
  a text[] NOT NULL DEFAULT '{}', r text[] NOT NULL DEFAULT '{}', c text[] NOT NULL DEFAULT '{}', i text[] NOT NULL DEFAULT '{}',
  version_date date NOT NULL,
  source text NOT NULL DEFAULT 'demo',
  PRIMARY KEY (company_id, project_id, sort)
);

CREATE OR REPLACE FUNCTION public.miniapp_raci(p_company uuid, p_project text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path TO 'public' AS $q$
  SELECT jsonb_build_object(
    'status', CASE WHEN EXISTS (SELECT 1 FROM raci_matrix x WHERE x.company_id = p_company AND x.project_id = p_project AND x.source = 'demo') THEN 'demo' ELSE 'set' END,
    'version_date', (SELECT max(x.version_date) FROM raci_matrix x WHERE x.company_id = p_company AND x.project_id = p_project),
    'roles', COALESCE((SELECT jsonb_agg(r.role ORDER BY r.sort) FROM raci_project_roles r WHERE r.company_id = p_company AND r.project_id = p_project), '[]'::jsonb),
    'matrix', COALESCE((SELECT jsonb_agg(jsonb_build_object('activity', x.activity, 'A', to_jsonb(x.a), 'R', to_jsonb(x.r), 'C', to_jsonb(x.c), 'I', to_jsonb(x.i)) ORDER BY x.sort)
                        FROM raci_matrix x WHERE x.company_id = p_company AND x.project_id = p_project), '[]'::jsonb));
$q$;

-- Ряд графіка: Витрачено = E-01 (години 4 стадій до week_start+6 ÷ плановий ETC 4 стадій), Готовність ПМа = E-02 (зважена по планових годинах), останні 12 знімків; формули як archi_snapshot_metrics (H-01).
CREATE OR REPLACE FUNCTION public.miniapp_spent_ready_weeks(p_company uuid, p_project text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path TO 'public' AS $q$
  WITH m AS (SELECT etc_plan_by_stage FROM project_metrics WHERE company_id = p_company AND project_id = p_project),
  st AS (SELECT unnest(ARRAY['МБР','ЕП','П','Р']) AS s),
  w AS (SELECT * FROM wr_weekly_snapshots WHERE company_id = p_company AND project_id = p_project ORDER BY week_start DESC LIMIT 12),
  pl AS (SELECT sum(COALESCE((m.etc_plan_by_stage ->> st.s)::numeric, 0)) AS bac FROM m CROSS JOIN st),
  rows AS (
    SELECT w.week_start,
      round(100 * (SELECT COALESCE(sum(t."години"), 0) FROM time_log t WHERE t.company_id = p_company AND t.project_id = p_project AND t."статус" = 'confirmed'
                   AND t."стадія" IN ('МБР','ЕП','П','Р') AND t."дата" <= w.week_start + 6) / NULLIF(pl.bac, 0), 1) AS spent_pct,
      (SELECT CASE WHEN count(rd) = 4 AND sum(ph) > 0 THEN round(100 * sum(rd / 100 * ph) / sum(ph), 1) END
         FROM (SELECT COALESCE((m.etc_plan_by_stage ->> st.s)::numeric, 0) AS ph,
                      COALESCE((w."готовність_pct" ->> st.s)::numeric, CASE WHEN COALESCE((m.etc_plan_by_stage ->> st.s)::numeric, 0) = 0 THEN 100 END) AS rd
               FROM m CROSS JOIN st) q) AS ready_pm_pct
    FROM w CROSS JOIN pl)
  SELECT COALESCE(jsonb_agg(jsonb_build_object('week_start', week_start, 'spent_pct', spent_pct, 'ready_pm_pct', ready_pm_pct) ORDER BY week_start), '[]'::jsonb) FROM rows;
$q$;

CREATE OR REPLACE FUNCTION public.miniapp_project(p_company uuid, p_project text, p_role text DEFAULT 'owner'::text, p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'::text))::date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO 'public'
AS $f$
DECLARE
  v_money boolean; stg text[] := ARRAY['МБР','ЕП','П','Р'];
  m public.project_metrics%ROWTYPE; rt record; w record; s text; sdj jsonb; d jsonb;
  ep numeric; ef numeric; ah numeric; gap numeric; stages jsonb := '[]'::jsonb; dls jsonb := '[]'::jsonb; bars jsonb := '[]'::jsonb;
  pdate date; fdate date; rdy numeric; blk jsonb; bl jsonb; help text; nstage text; hdr jsonb; weeks jsonb; acts jsonb; v_profit_fact numeric; mt jsonb := '[]'::jsonb;
BEGIN
  IF p_role IN ('owner','operator','pm') THEN v_money := true; ELSIF p_role = 'executor' THEN v_money := false;
  ELSE RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'role'); END IF;
  SELECT * INTO m FROM public.project_metrics pm WHERE pm.company_id = p_company AND pm.project_id = p_project;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'denied', false, 'reason', 'not_found'); END IF;
  SELECT * INTO rt FROM public.archi_report_today v WHERE v.company_id = p_company AND v.project_id = p_project;
  SELECT * INTO w FROM public.wr_weekly_snapshots x WHERE x.company_id = p_company AND x.project_id = p_project ORDER BY x.week_start DESC LIMIT 1;
  sdj := CASE WHEN jsonb_typeof(m.stage_data::jsonb) = 'object' THEN m.stage_data::jsonb ELSE '{}'::jsonb END;

  gap := CASE WHEN rt.etc_forecast_hours IS NOT NULL THEN rt.etc_fact_hours - rt.etc_forecast_hours END;
  bars := jsonb_build_array(jsonb_build_object('kind', 'plan', 'label', 'За планом', 'spent', round(rt.actual_hours, 1),
            'left', round(GREATEST(rt.etc_plan_hours - rt.actual_hours, 0), 1), 'overrun', round(GREATEST(rt.actual_hours - rt.etc_plan_hours, 0), 1), 'total', round(rt.etc_plan_hours, 1)));
  IF rt.etc_forecast_hours IS NOT NULL THEN
    bars := bars || jsonb_build_array(jsonb_build_object('kind', 'forecast', 'label', 'За прогнозом ПМа', 'spent', round(rt.actual_hours, 1), 'left', round(rt.etc_forecast_hours, 1),
            'overrun', round(GREATEST(rt.actual_hours + rt.etc_forecast_hours - rt.etc_plan_hours, 0), 1), 'total', round(rt.actual_hours + rt.etc_forecast_hours, 1)));
  END IF;

  FOREACH s IN ARRAY stg LOOP
    d := sdj -> s; ep := (d->>'etc_plan_hours')::numeric; ef := (d->>'etc_forecast_hours')::numeric; ah := COALESCE((d->>'actual_hours_live')::numeric, 0);
    IF ep IS NOT NULL AND ep > 0 THEN
      stages := stages || jsonb_build_array(jsonb_build_object('stage', s) || public.miniapp_cell(ep, ep - ah, ef, CASE WHEN ef IS NOT NULL THEN ep - ah - ef END, 'hours', 1));
    END IF;
    pdate := (SELECT p."дата_план" FROM public.payment_schedule p WHERE p.company_id = p_company AND p.project_id = p_project AND p."подія" = 'документація' AND p."стадія" = s ORDER BY p."дата_план" LIMIT 1);
    fdate := CASE WHEN COALESCE(w."дедлайн_прогноз_по_стадіях"->>s, '') <> '' THEN left(w."дедлайн_прогноз_по_стадіях"->>s, 10)::date END;
    rdy := CASE WHEN w."готовність_pct" ? s THEN (w."готовність_pct"->>s)::numeric END;
    IF pdate IS NOT NULL OR fdate IS NOT NULL OR rdy IS NOT NULL THEN
      dls := dls || jsonb_build_array(jsonb_build_object('stage', s, 'plan_date', pdate, 'forecast_date', fdate,
               'diff_days', CASE WHEN pdate IS NOT NULL AND fdate IS NOT NULL THEN pdate - fdate END, 'ready_pct', rdy,
               'tone', jsonb_build_object('plan', CASE WHEN pdate IS NULL THEN 'neutral' ELSE 'green' END,
                                          'diff', CASE WHEN pdate IS NOT NULL AND fdate IS NOT NULL THEN public.miniapp_tone((pdate - fdate)::numeric, 0) ELSE 'neutral' END, 'ready_pct', 'neutral')));
    END IF;
  END LOOP;

  nstage := (SELECT p."стадія" FROM public.payment_schedule p WHERE p.company_id = p_company AND p.project_id = p_project AND p."подія" = 'акт'
               AND NOT EXISTS (SELECT 1 FROM public.money_log x WHERE x.company_id = p.company_id AND x.project_id = p.project_id AND x."стадія" = p."стадія" AND x."тип" = 'акт_підписаний' AND x."статус" = 'confirmed')
             ORDER BY p."дата_план" LIMIT 1);
  acts := jsonb_build_object(
    'acts_to_plan', public.miniapp_cell(1.0, rt.acts_plan_idx, NULL, CASE WHEN rt.acts_plan_idx IS NOT NULL THEN rt.acts_plan_idx - 1.0 END, 'index', 2),
    'paid_to_acts', public.miniapp_cell(1.0, rt.paid_to_acts, NULL, CASE WHEN rt.paid_to_acts IS NOT NULL THEN rt.paid_to_acts - 1.0 END, 'index', 2),
    'nearest', jsonb_build_object('stage', nstage, 'date', COALESCE(rt.act_date, m.nearest_act_date), 'probability_of_10', COALESCE(rt.act_prob, m.nearest_act_probability)));

  bl := w."блокер";
  blk := CASE WHEN w.id IS NULL THEN jsonb_build_object('none', NULL)
              WHEN bl IS NOT NULL AND jsonb_typeof(bl->'types') = 'array' AND jsonb_array_length(bl->'types') > 0 THEN
                jsonb_build_object('none', false, 'types', bl->'types', 'since', bl->>'since',
                  'days', CASE WHEN COALESCE(bl->>'since', '') <> '' THEN p_asof - left(bl->>'since', 10)::date END, 'need', bl->>'need')
              ELSE jsonb_build_object('none', true, 'types', '[]'::jsonb) END;
  help := btrim(COALESCE(w.help_needed, ''));
  IF lower(regexp_replace(help, '[.\s]', '', 'g')) IN ('', 'немає', 'непотрібна', 'непотрібно', '(беззауважень)', '(непотрібно)') THEN help := NULL; END IF;

  weeks := COALESCE((SELECT jsonb_agg(jsonb_build_object('week_start', x.week_start, 'budget_uah', x.budget_uah, 'owner_money_uah', x.owner_money_uah, 'idx', x.idx,
               'tone_idx', CASE WHEN x.idx IS NULL THEN 'neutral' ELSE public.miniapp_tone(x.idx - 1, 2) END) ORDER BY x.week_start DESC)
             FROM (SELECT * FROM public.archi_weekly_progress y WHERE y.company_id = p_company AND y.project_id = p_project ORDER BY y.week_start DESC LIMIT 8) x), '[]'::jsonb);

  v_profit_fact := CASE WHEN COALESCE(m.money_received, 0) > 0 THEN COALESCE(m.acts_amount, 0) - COALESCE(m.actual_cost, 0) END;
  mt := jsonb_build_array(jsonb_build_object('row', 'rent', 'label', 'Рентабельність') || public.miniapp_cell(m.profitability_plan_pct, NULL, m.profitability_forecast_pct,
          CASE WHEN m.profitability_forecast_pct IS NOT NULL THEN m.profitability_forecast_pct - m.profitability_plan_pct END, 'pct', 1));
  IF v_money THEN
    mt := jsonb_build_array(jsonb_build_object('row', 'profit', 'label', 'Прибуток') || public.miniapp_cell(m.profit_plan, v_profit_fact, m.profit_forecast,
            CASE WHEN m.profit_forecast IS NOT NULL THEN m.profit_forecast - m.profit_plan END, 'uah', 0)) || mt
          || jsonb_build_array(jsonb_build_object('row', 'cost', 'label', 'Собівартість') || public.miniapp_cell(m.bac, m.actual_cost, m.cost_final_forecast,
            CASE WHEN m.cost_final_forecast IS NOT NULL THEN m.bac - m.cost_final_forecast END, 'uah', 0));
    hdr := jsonb_build_object('id', p_project, 'as_of', (m.data_updated_at AT TIME ZONE 'Europe/Kyiv')::date,
             'profit_forecast', jsonb_build_object('value', round(m.profit_forecast), 'to_plan', CASE WHEN m.profit_forecast IS NOT NULL THEN round(m.profit_forecast - m.profit_plan) END, 'unit', 'uah',
               'tone', jsonb_build_object('value', public.miniapp_tone(m.profit_forecast - m.profit_plan, 0), 'to_plan', public.miniapp_tone(m.profit_forecast - m.profit_plan, 0))),
             'money_table', mt);
  ELSE
    hdr := jsonb_build_object('id', p_project, 'as_of', (m.data_updated_at AT TIME ZONE 'Europe/Kyiv')::date, 'money_table', mt,
             'money_hidden_note', 'Гроші приховано для вашої ролі. Години, терміни й готовність доступні.');
  END IF;

  RETURN jsonb_build_object('schema', 'miniapp/1', 'page', 'project', 'role', p_role, 'company_id', p_company, 'project_id', p_project,
    'as_of', (m.data_updated_at AT TIME ZONE 'Europe/Kyiv')::date, 'ok', true,
    'data', jsonb_build_object(
      'header', hdr,
      'spent_ready', jsonb_build_object('spent_pct', rt.spent_pct, 'ready_pm_pct', rt.ready_pm_pct, 'weeks', public.miniapp_spent_ready_weeks(p_company, p_project)),
      'etc', jsonb_build_object('plan_hours', round(rt.etc_plan_hours, 1), 'fact_hours', round(rt.etc_fact_hours, 1), 'forecast_hours', round(rt.etc_forecast_hours, 1), 'gap_hours', round(gap, 1),
               'tone', jsonb_build_object('plan', 'green', 'fact', 'neutral', 'forecast', CASE WHEN gap IS NULL THEN 'neutral' ELSE public.miniapp_tone(gap, 1) END, 'gap', public.miniapp_tone(gap, 1)),
               'bars', bars, 'stages', stages,
               'total', public.miniapp_cell(rt.etc_plan_hours, rt.etc_fact_hours, rt.etc_forecast_hours, gap, 'hours', 1)),
      'deadlines', jsonb_build_object('stages', dls),
      'acts', acts, 'blocker', blk, 'doc_probability', jsonb_build_object('value', w."ймовірність_документації"), 'help_text', help,
      'raci', public.miniapp_raci(p_company, p_project))
    || CASE WHEN v_money THEN jsonb_build_object('owner_money', jsonb_build_object('weeks', weeks), 'koshtorys_link', jsonb_build_object('page', 'koshtorys')) ELSE '{}'::jsonb END);
END $f$;


-- Демо-розстановка (дошка Raci.dc.html, версія 28.11.2026) для DEMO-01…DEMO-10 компанії проєкту.
INSERT INTO public.raci_project_roles (company_id, project_id, sort, role, source)
SELECT pm.company_id, pm.project_id, r.sort, r.role, 'demo'
FROM public.project_metrics pm
CROSS JOIN (VALUES (1,'Архітектор 1'),(2,'Архітектор 2'),(3,'Конструктор 1'),(4,'Конструктор 2'),(5,'Підрядник 1'),(6,'ПМ'),(7,'Представники замовника')) r(sort, role)
WHERE pm.project_id ~ '^DEMO-(0[1-9]|10)$'
ON CONFLICT DO NOTHING;

INSERT INTO public.raci_matrix (company_id, project_id, sort, activity, a, r, c, i, version_date, source)
SELECT pm.company_id, pm.project_id, x.sort, x.activity, x.a, x.r, x.c, x.i, DATE '2026-11-28', 'demo'
FROM public.project_metrics pm
CROSS JOIN (VALUES
 (1,'Години й готовність розділу', ARRAY['ПМ'], ARRAY['Архітектор 1','Архітектор 2','Конструктор 1','Конструктор 2'], ARRAY[]::text[], ARRAY[]::text[]),
 (2,'Тижневий звіт ПМа', ARRAY['Власник'], ARRAY['ПМ'], ARRAY[]::text[], ARRAY[]::text[]),
 (3,'Дедлайн документації', ARRAY['ПМ'], ARRAY['Архітектор 1','Архітектор 2','Конструктор 1','Конструктор 2','Підрядник 1'], ARRAY[]::text[], ARRAY['Представники замовника']),
 (4,'Прострочений акт', ARRAY['Власник'], ARRAY['ПМ'], ARRAY['Представники замовника'], ARRAY[]::text[]),
 (5,'Прогноз ETC', ARRAY['Власник'], ARRAY['ПМ'], ARRAY['Архітектор 1','Конструктор 1'], ARRAY[]::text[]),
 (6,'Неоплата клієнтом', ARRAY['Власник'], ARRAY['ПМ'], ARRAY['Представники замовника'], ARRAY[]::text[]),
 (7,'Рентабельність нижче плану', ARRAY['Власник'], ARRAY['ПМ'], ARRAY['Комерційний директор'], ARRAY[]::text[])
) x(sort, activity, a, r, c, i)
WHERE pm.project_id ~ '^DEMO-(0[1-9]|10)$'
ON CONFLICT DO NOTHING;
