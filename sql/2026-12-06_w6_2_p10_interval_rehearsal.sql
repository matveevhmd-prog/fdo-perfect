-- Репетиція: застосовує нову функцію й падає з RAISE EXCEPTION, тому вся транзакція відкочується. Запускати одним викликом.
CREATE TEMP TABLE rh_old AS SELECT public.miniapp_portfolio('00000000-0000-4000-8000-000000000001','owner',NULL) o, public.miniapp_portfolio('00000000-0000-4000-8000-000000000001','executor',NULL) e, md5(pg_get_functiondef('public.miniapp_portfolio(uuid,text,date)'::regprocedure)) h;
CREATE OR REPLACE FUNCTION public.miniapp_portfolio(p_company uuid, p_role text DEFAULT 'owner', p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'))::date)
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO 'public' AS $f$
DECLARE
  v_money boolean; v_conv constant numeric := 0.2;
  pl_proj numeric; pl_hours numeric; pl_contract numeric; pl_profit numeric;
  kp_year numeric; a record; v_asof date; v_plan jsonb; v_wp jsonb; v_note text; v_list jsonb; v_sum jsonb;
  v_rent_plan numeric; v_rent_f numeric; v_rent_fc numeric; v_proj_fact numeric; v_proj_fc numeric; v_done_f numeric; v_done_fc numeric;
BEGIN
  IF p_role IN ('owner','operator','pm') THEN v_money := true; ELSIF p_role = 'executor' THEN v_money := false;
  ELSE RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'role'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.companies c WHERE c.company_id = p_company) THEN
    RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'access');
  END IF;
  pl_proj := public.archi_threshold_req(p_company, 'plan_year_projects'); pl_hours := public.archi_threshold_req(p_company, 'plan_year_hours');
  pl_contract := public.archi_threshold_req(p_company, 'plan_year_contract'); pl_profit := public.archi_threshold_req(p_company, 'plan_year_profit');
  SELECT COALESCE(sum(k.count), 0) INTO kp_year FROM public.kp_log k WHERE k.company_id = p_company AND k.logged_at >= date_trunc('year', p_asof::timestamp);

  WITH m AS (
    SELECT pm.*, (COALESCE(pm.contract_type, '') = 'visit') AS is_an,
           CASE WHEN jsonb_typeof(pm.stage_data::jsonb) = 'object' THEN pm.stage_data::jsonb ELSE '{}'::jsonb END AS sdj
    FROM public.project_metrics pm WHERE pm.company_id = p_company
  ), h AS (
    SELECT m.project_id,
           (SELECT sum((d.value->>'etc_plan_hours')::numeric) FROM jsonb_each(m.sdj) d WHERE d.key IN ('МБР','ЕП','П','Р')) AS bac_h,
           (SELECT sum(COALESCE((d.value->>'actual_hours_live')::numeric, 0)) FROM jsonb_each(m.sdj) d WHERE d.key IN ('МБР','ЕП','П','Р')) AS ac_h
    FROM m
  )
  SELECT
    count(*) FILTER (WHERE NOT m.is_an AND (m.contract_amount IS NOT NULL OR m.contract_file_url IS NOT NULL)) AS n_contr,
    COALESCE(sum(m.actual_hours), 0) AS wl_fact, COALESCE(sum(m.etc_forecast_total_hours), 0) AS wl_fc,
    sum(m.earned_value_contract / m.contract_amount * h.bac_h) FILTER (WHERE NOT m.is_an AND m.earned_value_contract IS NOT NULL AND m.contract_amount > 0 AND h.bac_h IS NOT NULL) AS ev_h,
    sum(h.ac_h) FILTER (WHERE NOT m.is_an AND m.earned_value_contract IS NOT NULL AND m.contract_amount > 0 AND h.bac_h IS NOT NULL) AS ac_h_ev,
    sum(h.bac_h) FILTER (WHERE NOT m.is_an AND m.etc_forecast_total_hours IS NOT NULL AND h.bac_h IS NOT NULL) AS bac_fc,
    sum(h.ac_h + m.etc_forecast_total_hours) FILTER (WHERE NOT m.is_an AND m.etc_forecast_total_hours IS NOT NULL AND h.bac_h IS NOT NULL) AS eac_fc,
    sum(COALESCE(m.acts_amount, 0) - COALESCE(m.actual_cost, 0)) FILTER (WHERE COALESCE(m.money_received, 0) > 0) AS profit_fact,
    sum(COALESCE(m.acts_amount, 0)) FILTER (WHERE COALESCE(m.money_received, 0) > 0) AS acts_base,
    sum(m.profit_forecast) AS profit_fc, sum(m.contract_amount) FILTER (WHERE m.profit_forecast IS NOT NULL) AS ctr_fc,
    max(m.data_updated_at) AS upd
  INTO a FROM m LEFT JOIN h USING (project_id);

  v_asof := (a.upd AT TIME ZONE 'Europe/Kyiv')::date;
  v_proj_fact := a.n_contr; v_proj_fc := a.n_contr + round(kp_year * v_conv);
  v_done_f := CASE WHEN a.ac_h_ev > 0 THEN round(a.ev_h / a.ac_h_ev, 2) END;
  v_done_fc := CASE WHEN a.eac_fc > 0 THEN round(a.bac_fc / a.eac_fc, 2) END;
  v_rent_plan := CASE WHEN pl_contract > 0 THEN pl_profit / pl_contract * 100 END;
  v_rent_f := CASE WHEN a.acts_base > 0 THEN a.profit_fact / a.acts_base * 100 END;
  v_rent_fc := CASE WHEN a.ctr_fc > 0 THEN a.profit_fc / a.ctr_fc * 100 END;

  v_plan := jsonb_build_object(
    'projects', public.miniapp_cell(pl_proj, v_proj_fact, v_proj_fc, v_proj_fc - pl_proj, 'pcs', 0),
    'workload', public.miniapp_cell(pl_hours, a.wl_fact, a.wl_fc, a.wl_fact + a.wl_fc - pl_hours, 'hours', 0),
    'done_to_spent', public.miniapp_cell(1.0, v_done_f, v_done_fc, v_done_fc - 1.0, 'index', 2),
    'rent_contract', public.miniapp_cell(v_rent_plan, v_rent_f, v_rent_fc, v_rent_fc - v_rent_plan, 'pct', 1),
    'kp_sent', public.miniapp_cell(round(pl_proj / v_conv), kp_year, NULL, NULL, 'pcs', 0),
    'contracts_signed', public.miniapp_cell(pl_proj, v_proj_fact, round(kp_year * v_conv), round(kp_year * v_conv) - pl_proj, 'pcs', 0));
  IF v_money THEN
    v_plan := v_plan || jsonb_build_object('profit', public.miniapp_cell(pl_profit, a.profit_fact, a.profit_fc, a.profit_fc - pl_profit, 'uah', 0));
  END IF;

  -- P-10 портфеля: Σ по проєктах по тижнях, брутто (п. 11); бюджет, витрати, «за гроші власника» — суми по рядках, індекс = Σ бюджет ÷ Σ витрати.
  WITH w AS (
    SELECT week_start, min(prev_week) AS pw, sum(budget_uah) AS b, sum(owner_money_uah) AS o, sum(cost_uah) AS c,
           array_agg(project_id ORDER BY project_id) FILTER (WHERE budget_uah > 0 AND cost_uah = 0) AS nh
    FROM public.archi_weekly_progress WHERE company_id = p_company GROUP BY week_start ORDER BY week_start DESC LIMIT 8)
  SELECT COALESCE(jsonb_agg(jsonb_build_object('week_start', week_start, 'prev_week', pw, 'span_weeks', (week_start - pw) / 7,
           'budget_uah', b, 'owner_money_uah', o,
           'idx', CASE WHEN c > 0 THEN round(b / c, 2) END, 'tone_idx', CASE WHEN c > 0 THEN public.miniapp_tone(round(b / c, 2) - 1, 2) ELSE 'neutral' END,
           'no_hours_projects', to_jsonb(COALESCE(nh, ARRAY[]::text[]))) ORDER BY week_start DESC), '[]'::jsonb),
         NULLIF(concat_ws(E'\n',
           string_agg(to_char(week_start, 'DD.MM') || ' — годин за період не внесено, індекс не рахується', E'\n' ORDER BY week_start DESC) FILTER (WHERE c IS NULL OR c = 0),
           string_agg(to_char(week_start, 'DD.MM') || ' — ' || array_to_string(nh, ', ') || ': приріст без списаних годин', E'\n' ORDER BY week_start DESC) FILTER (WHERE nh IS NOT NULL)), '')
  INTO v_wp, v_note FROM w;

  -- Список проєктів (п. 48): збиток зверху, далі прострочення найстарішого акта (E-06), далі код; без прогнозу — в кінці.
  WITH m AS (SELECT * FROM public.project_metrics pm WHERE pm.company_id = p_company AND COALESCE(pm.contract_type, '') <> 'visit'),
  od AS (
    SELECT p.project_id, (p_asof - min(p."дата_план"))::int AS days
    FROM public.payment_schedule p
    WHERE p.company_id = p_company AND p."подія" = 'акт' AND p."дата_план" <= p_asof
      AND NOT EXISTS (SELECT 1 FROM public.money_log x WHERE x.company_id = p.company_id AND x.project_id = p.project_id AND x."стадія" = p."стадія"
                      AND x."тип" = 'акт_підписаний' AND x."статус" = 'confirmed' AND x."дата" <= p_asof)
    GROUP BY p.project_id),
  r AS (
    SELECT m.project_id, (m.profit_forecast IS NULL) AS no_fc, CASE WHEN m.profit_forecast IS NOT NULL THEN round(m.profit_forecast - m.profit_plan) END AS d, od.days
    FROM m LEFT JOIN od USING (project_id)),
  o AS (
    SELECT r.*, row_number() OVER (ORDER BY r.no_fc, (CASE WHEN r.d < 0 THEN 0 ELSE 1 END), CASE WHEN r.d < 0 THEN r.d END, COALESCE(r.days, 0) DESC, r.project_id)::int AS ord FROM r)
  SELECT COALESCE(jsonb_agg(jsonb_build_object('id', o.project_id, 'status', CASE WHEN o.no_fc OR o.d < 0 THEN 'red' ELSE 'green' END,
           'no_forecast', o.no_fc, 'order_key', o.ord)
           || CASE WHEN v_money THEN jsonb_build_object('profit_diff', o.d) ELSE '{}'::jsonb END ORDER BY o.ord), '[]'::jsonb),
         jsonb_build_object('total', count(*), 'below_plan', count(*) FILTER (WHERE o.d < 0), 'in_plan', count(*) FILTER (WHERE o.d >= 0), 'no_forecast', count(*) FILTER (WHERE o.no_fc))
           || CASE WHEN v_money THEN jsonb_build_object('below_plan_uah', COALESCE(sum(o.d) FILTER (WHERE o.d < 0), 0), 'in_plan_uah', COALESCE(sum(o.d) FILTER (WHERE o.d >= 0), 0)) ELSE '{}'::jsonb END
  INTO v_list, v_sum FROM o;

  RETURN jsonb_build_object('schema', 'miniapp/1', 'page', 'portfolio', 'role', p_role, 'company_id', p_company, 'project_id', NULL, 'as_of', v_asof, 'ok', true,
    'data', jsonb_build_object('plan_year', v_plan, 'projects_summary', v_sum, 'projects', v_list)
            || CASE WHEN v_money THEN jsonb_build_object('weekly_progress', v_wp, 'weekly_progress_note', v_note) ELSE '{}'::jsonb END);
END $f$;

DO $r$
DECLARE r record; d record; o_new jsonb; e_new jsonb; msg text := '';
BEGIN
  SELECT * INTO r FROM rh_old;
  o_new := public.miniapp_portfolio('00000000-0000-4000-8000-000000000001','owner',NULL); e_new := public.miniapp_portfolio('00000000-0000-4000-8000-000000000001','executor',NULL);
  msg := msg || 'md5 до: ' || r.h || E'\n';
  msg := msg || 'executor без змін: ' || (r.e = e_new)::text || E'\n';
  msg := msg || 'owner без weekly збігається: ' || ((r.o #- '{data,weekly_progress}' #- '{data,weekly_progress_note}') = (o_new #- '{data,weekly_progress}' #- '{data,weekly_progress_note}'))::text || E'\n';
  msg := msg || 'рядків: ' || jsonb_array_length(r.o#>'{data,weekly_progress}') || '/' || jsonb_array_length(o_new#>'{data,weekly_progress}') || E'\n';
  msg := msg || 'спільні ключі рядків збігаються: ' || (SELECT bool_and((a - 'prev_week' - 'span_weeks' - 'no_hours_projects') = b) FROM jsonb_array_elements(o_new#>'{data,weekly_progress}') WITH ORDINALITY x(a,i) JOIN jsonb_array_elements(r.o#>'{data,weekly_progress}') WITH ORDINALITY y(b,j) ON i=j)::text || E'\n';
  FOR d IN SELECT x->>'week_start' ws, x->>'prev_week' pw, x->>'span_weeks' sp, x->'no_hours_projects' nh FROM jsonb_array_elements(o_new#>'{data,weekly_progress}') x LOOP
    msg := msg || d.ws || ' prev=' || COALESCE(d.pw,'-') || ' span=' || COALESCE(d.sp,'-') || ' nh=' || d.nh::text || E'\n';
  END LOOP;
  msg := msg || 'note: ' || COALESCE(o_new#>>'{data,weekly_progress_note}','(null)') || E'\n';
  msg := msg || 'executor має weekly: ' || ((e_new->'data') ? 'weekly_progress')::text || '; yellow: ' || (o_new::text LIKE '%yellow%')::text;
  RAISE EXCEPTION 'REHEARSAL: %', msg;
END $r$;
