-- W6.2 крок 2: РЕПЕТИЦІЯ. Виконувати ОДНИМ викликом (неявна транзакція): усе скасовується RAISE EXCEPTION у кінці; результат — у тексті помилки «REHEARSAL OK/FAIL».
-- Перевірки: звірка з archi_portfolio_cards (+АН вручну), порядок і profit_diff проти archi_morning_brief_core.deviations, знак etc.gap_hours проти archi_report_today, скан ключів грошей у гілці executor і жовтого, тест N компаній.
-- W6.2 крок 2: SQL-функції сторінок Mini App (контракт docs/W6_2_JSON_CONTRACT.md §2, §3, §10). ДОДАВАННЯ: нових об'єктів чотири (miniapp_tone, miniapp_cell, miniapp_portfolio, miniapp_project); наявні функції/в'ю/n8n не змінюються.
-- СТАТУС: ЧЕРНЕТКА, НЕ ЗАСТОСОВАНО до живої бази (живий запис — лише за прямим «так» власника, CLAUDE.md п. 18 / стоп-тригер а).
-- Відкат: sql/2026-12-04_w6_2_miniapp_functions_rollback.sql. Репетиція: sql/2026-12-04_w6_2_miniapp_functions_rehearsal.sql.
-- Місце: W6.2 крок 2, формули й кольори лише в SQL (п. 31, 51). Фронтенд і n8n лише відображають.
-- Рішення: АН у P-02/P-05/P-07 (п. 53); P-10 портфеля — Σ по проєктах брутто (п. 11); знак etc.gap_hours = ETC_факт − ETC_прогноз (п. 15, H-02);
--   executor: гроші не повертаються як ключі (п. 39), рентабельність у % лишається (п. 58); E-06/E-07 лишаються, суми актів і оплат — ні.
-- Ролі: owner, operator — повний набір; executor і pm — без грошей (рішення власника 04.12.2026: ПМ бачить як виконавець); інші ролі — {"ok":false,"denied":true,"reason":"role"}.
-- Константа конверсії КП→договір 0,2 (FORMULAS P-06, власник 16.10.2026) тримається в коді як v_conv; перенесення в company_thresholds — борг (W1.5).

CREATE OR REPLACE FUNCTION public.miniapp_tone(p numeric, p_dec int DEFAULT 0)
 RETURNS text LANGUAGE sql IMMUTABLE AS $f$
  SELECT CASE WHEN p IS NULL THEN 'neutral' WHEN round(p, p_dec) < 0 THEN 'red' ELSE 'green' END
$f$;

-- Клітинка «План / Факт / Прогноз / Різниця» (контракт §1.2): план — завжди green (п. 53), факт — neutral, прогноз і різниця — за знаком різниці по значенню, округленому як на екрані (п. 15).
CREATE OR REPLACE FUNCTION public.miniapp_cell(p_plan numeric, p_fact numeric, p_forecast numeric, p_diff numeric, p_unit text, p_dec int DEFAULT 0)
 RETURNS jsonb LANGUAGE sql IMMUTABLE AS $f$
  SELECT jsonb_build_object('plan', round(p_plan, p_dec), 'fact', round(p_fact, p_dec), 'forecast', round(p_forecast, p_dec), 'diff', round(p_diff, p_dec), 'unit', p_unit,
    'tone', jsonb_build_object('plan', CASE WHEN p_plan IS NULL THEN 'neutral' ELSE 'green' END, 'fact', 'neutral',
                               'forecast', CASE WHEN p_forecast IS NULL THEN 'neutral' ELSE public.miniapp_tone(p_diff, p_dec) END,
                               'diff', public.miniapp_tone(p_diff, p_dec)))
$f$;

CREATE OR REPLACE FUNCTION public.miniapp_portfolio(p_company uuid, p_role text DEFAULT 'owner', p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'))::date)
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO 'public' AS $f$
DECLARE
  v_money boolean; v_conv constant numeric := 0.2;
  pl_proj numeric; pl_hours numeric; pl_contract numeric; pl_profit numeric;
  kp_year numeric; a record; v_asof date; v_plan jsonb; v_wp jsonb; v_note text; v_list jsonb; v_sum jsonb;
  v_rent_plan numeric; v_rent_f numeric; v_rent_fc numeric; v_proj_fact numeric; v_proj_fc numeric; v_done_f numeric; v_done_fc numeric;
BEGIN
  IF p_role IN ('owner','operator') THEN v_money := true; ELSIF p_role IN ('executor','pm') THEN v_money := false;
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
    SELECT week_start, sum(budget_uah) AS b, sum(owner_money_uah) AS o, sum(cost_uah) AS c
    FROM public.archi_weekly_progress WHERE company_id = p_company GROUP BY week_start ORDER BY week_start DESC LIMIT 8)
  SELECT COALESCE(jsonb_agg(jsonb_build_object('week_start', week_start, 'budget_uah', b, 'owner_money_uah', o,
           'idx', CASE WHEN c > 0 THEN round(b / c, 2) END, 'tone_idx', CASE WHEN c > 0 THEN public.miniapp_tone(round(b / c, 2) - 1, 2) ELSE 'neutral' END) ORDER BY week_start DESC), '[]'::jsonb),
         string_agg(to_char(week_start, 'DD.MM') || ' — годин за період не внесено, індекс не рахується', E'\n' ORDER BY week_start DESC) FILTER (WHERE c IS NULL OR c = 0)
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

CREATE OR REPLACE FUNCTION public.miniapp_project(p_company uuid, p_project text, p_role text DEFAULT 'owner', p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'))::date)
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO 'public' AS $f$
DECLARE
  v_money boolean; stg text[] := ARRAY['МБР','ЕП','П','Р'];
  m public.project_metrics%ROWTYPE; rt record; w record; s text; sdj jsonb; d jsonb;
  ep numeric; ef numeric; ah numeric; gap numeric; stages jsonb := '[]'::jsonb; dls jsonb := '[]'::jsonb; bars jsonb := '[]'::jsonb;
  pdate date; fdate date; rdy numeric; blk jsonb; bl jsonb; help text; nstage text; hdr jsonb; weeks jsonb; acts jsonb; v_profit_fact numeric; mt jsonb := '[]'::jsonb;
BEGIN
  IF p_role IN ('owner','operator') THEN v_money := true; ELSIF p_role IN ('executor','pm') THEN v_money := false;
  ELSE RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'role'); END IF;
  SELECT * INTO m FROM public.project_metrics pm WHERE pm.company_id = p_company AND pm.project_id = p_project;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'denied', false, 'reason', 'not_found'); END IF;
  SELECT * INTO rt FROM public.archi_report_today v WHERE v.company_id = p_company AND v.project_id = p_project;
  SELECT * INTO w FROM public.wr_weekly_snapshots x WHERE x.company_id = p_company AND x.project_id = p_project ORDER BY x.week_start DESC LIMIT 1;
  sdj := CASE WHEN jsonb_typeof(m.stage_data::jsonb) = 'object' THEN m.stage_data::jsonb ELSE '{}'::jsonb END;

  -- ETC (F-23, F-06, H-02): Різниця = ETC_факт − ETC_прогноз (знак екрана, п. 15; у SQL-в'ю etc_gap_hours протилежний знак).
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

  -- Акти й оплати (E-06, E-07): індекси, план = 1,00; суми не повертаються. Найближчий акт — F-18.
  nstage := (SELECT p."стадія" FROM public.payment_schedule p WHERE p.company_id = p_company AND p.project_id = p_project AND p."подія" = 'акт'
               AND NOT EXISTS (SELECT 1 FROM public.money_log x WHERE x.company_id = p.company_id AND x.project_id = p.project_id AND x."стадія" = p."стадія" AND x."тип" = 'акт_підписаний' AND x."статус" = 'confirmed')
             ORDER BY p."дата_план" LIMIT 1);
  acts := jsonb_build_object(
    'acts_to_plan', public.miniapp_cell(1.0, rt.acts_plan_idx, NULL, CASE WHEN rt.acts_plan_idx IS NOT NULL THEN rt.acts_plan_idx - 1.0 END, 'index', 2),
    'paid_to_acts', public.miniapp_cell(1.0, rt.paid_to_acts, NULL, CASE WHEN rt.paid_to_acts IS NOT NULL THEN rt.paid_to_acts - 1.0 END, 'index', 2),
    'nearest', jsonb_build_object('stage', nstage, 'date', COALESCE(rt.act_date, m.nearest_act_date), 'probability_of_10', COALESCE(rt.act_prob, m.nearest_act_probability)));

  -- Блокер (S-11) і «Потрібна допомога» (S-13): лише зі слів ПМа з останнього звіту (п. 9); немає звіту — none = null.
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

  -- Гроші проєкту (F-14, F-25, F-13/F-02): прибуток і собівартість — лише owner; рентабельність (F-15) у % — усім (п. 58); факт рентабельності не визначений у FORMULAS по проєкту — null.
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
      'spent_ready', jsonb_build_object('spent_pct', rt.spent_pct, 'ready_pm_pct', rt.ready_pm_pct),
      'etc', jsonb_build_object('plan_hours', round(rt.etc_plan_hours, 1), 'fact_hours', round(rt.etc_fact_hours, 1), 'forecast_hours', round(rt.etc_forecast_hours, 1), 'gap_hours', round(gap, 1),
               'tone', jsonb_build_object('plan', 'green', 'fact', 'neutral', 'forecast', CASE WHEN gap IS NULL THEN 'neutral' ELSE public.miniapp_tone(gap, 1) END, 'gap', public.miniapp_tone(gap, 1)),
               'bars', bars, 'stages', stages,
               'total', public.miniapp_cell(rt.etc_plan_hours, rt.etc_fact_hours, rt.etc_forecast_hours, gap, 'hours', 1)),
      'deadlines', jsonb_build_object('stages', dls),
      'acts', acts, 'blocker', blk, 'doc_probability', jsonb_build_object('value', w."ймовірність_документації"), 'help_text', help,
      'raci', jsonb_build_object('status', 'demo', 'roles', '[]'::jsonb, 'matrix', '[]'::jsonb))
    || CASE WHEN v_money THEN jsonb_build_object('owner_money', jsonb_build_object('weeks', weeks), 'koshtorys_link', jsonb_build_object('page', 'koshtorys')) ELSE '{}'::jsonb END);
END $f$;

DO $r$
DECLARE c uuid := '00000000-0000-4000-8000-000000000001'; ca uuid := '00000000-0000-4000-8000-0000000000a1'; asof date := (now() AT TIME ZONE 'Europe/Kyiv')::date;
  po jsonb; pe jsonb; pr jsonb; pre jsonb; fails text := ''; rep jsonb := '{}'; pid text; core jsonb; ord_mine text; ord_core text; n int; hero jsonb; an_pf numeric; t text;
BEGIN
  po := miniapp_portfolio(c, 'owner', asof); pe := miniapp_portfolio(c, 'executor', asof);
  rep := rep || jsonb_build_object('portfolio_owner', po->'data'->'plan_year', 'summary', po->'data'->'projects_summary', 'as_of', po->'as_of', 'weekly', po->'data'->'weekly_progress', 'note', po->'data'->'weekly_progress_note');
  -- 1. звірка з archi_portfolio_cards (без АН) + АН вручну
  hero := archi_portfolio_cards(c, asof)->'hero_values';
  SELECT COALESCE(sum(profit_forecast),0) INTO an_pf FROM project_metrics WHERE company_id=c AND contract_type='visit';
  IF abs((po->'data'->'plan_year'->'profit'->>'forecast')::numeric - ((hero->>'profit_forecast')::numeric + an_pf)) > 1 THEN fails := fails || ' profit_forecast != cards + AN '; END IF;
  rep := rep || jsonb_build_object('cards_profit_fc', hero->'profit_forecast', 'an_pf', an_pf);
  -- 2. порядок і profit_diff проти archi_morning_brief_core.deviations
  core := archi_morning_brief_core(c, asof);
  SELECT string_agg(d->>'project_id', ',' ORDER BY ord) INTO ord_core FROM jsonb_array_elements(core->'deviations') WITH ORDINALITY x(d, ord);
  SELECT string_agg(e->>'id', ',' ORDER BY (e->>'order_key')::int) INTO ord_mine FROM jsonb_array_elements(po->'data'->'projects') e;
  rep := rep || jsonb_build_object('ord_core', ord_core, 'ord_mine', ord_mine);
  IF ord_core IS DISTINCT FROM ord_mine THEN fails := fails || '  order!=core  '; END IF;
  SELECT count(*) INTO n FROM jsonb_array_elements(po->'data'->'projects') e JOIN jsonb_array_elements(core->'deviations') d ON d->>'project_id' = e->>'id' WHERE (d->>'profit_diff')::numeric IS DISTINCT FROM (e->>'profit_diff')::numeric;
  IF n > 0 THEN fails := fails || ('profit_diff розбіжностей: ' || n); END IF;
  -- 3. лічильники проти cards.counts
  IF (po->'data'->'projects_summary'->>'total')::int <> (SELECT count(*) FROM project_metrics WHERE company_id=c AND COALESCE(contract_type,'')<>'visit') THEN fails := fails || ' total '; END IF;
  -- 4. executor: ключі грошей відсутні
  t := pe::text;
  IF t ~ '"uah"|_uah|"profit"|owner_money|weekly_progress|profit_diff|below_plan_uah' THEN fails := fails || ('portfolio executor money keys: ' || substring(t from '"uah"|_uah|"profit"|owner_money|weekly_progress|profit_diff|below_plan_uah')); END IF;
  IF pe->'data'->'plan_year'->'rent_contract' IS NULL THEN fails := fails || ' executor rent_contract missing '; END IF;
  -- 5. проєкти: усі, обидві ролі
  FOR pid IN SELECT project_id FROM project_metrics WHERE company_id=c ORDER BY 1 LOOP
    pr := miniapp_project(c, pid, 'owner', asof); pre := miniapp_project(c, pid, 'executor', asof);
    IF (pr->>'ok')::boolean IS NOT TRUE OR (pre->>'ok')::boolean IS NOT TRUE THEN fails := fails || ('project not ok ' || pid); CONTINUE; END IF;
    -- знак gap = -(etc_gap_hours з в'ю)
    SELECT count(*) INTO n FROM archi_report_today v WHERE v.company_id=c AND v.project_id=pid AND v.etc_forecast_hours IS NOT NULL
      AND abs((pr->'data'->'etc'->>'gap_hours')::numeric + v.etc_gap_hours) > 0.11;
    IF n > 0 THEN fails := fails || ('gap sign ' || pid); END IF;
    -- профіт прогноз проти project_metrics
    SELECT count(*) INTO n FROM project_metrics m WHERE m.company_id=c AND m.project_id=pid AND m.profit_forecast IS NOT NULL
      AND abs((pr->'data'->'header'->'profit_forecast'->>'value')::numeric - round(m.profit_forecast)) > 0;
    IF n > 0 THEN fails := fails || ('profit_forecast ' || pid); END IF;
    t := pre::text;
    IF t ~ '"uah"|_uah|"profit"|"cost"|owner_money|koshtorys_link|budget|contract_amount|acts_amount|"yellow"' THEN fails := fails || ('project executor money/yellow ' || pid); END IF;
    IF pr::text ~ '"yellow"' THEN fails := fails || ('owner yellow ' || pid); END IF;
    IF pre->'data'->'header'->'money_hidden_note' IS NULL THEN fails := fails || ('no hidden note ' || pid); END IF;
  END LOOP;
  rep := rep || jsonb_build_object('demo07_owner', miniapp_project(c,'DEMO-07','owner',asof), 'demo07_exec_keys', (SELECT jsonb_agg(k) FROM jsonb_object_keys(miniapp_project(c,'DEMO-07','executor',asof)->'data') k));
  -- 6. N компаній: ARCHIVE — лише свої проєкти; невідомий uuid — denied; чужий проєкт — not_found
  pr := miniapp_portfolio(ca, 'owner', asof);
  IF (pr->'data'->'projects_summary'->>'total')::int <> (SELECT count(*) FROM project_metrics WHERE company_id=ca AND COALESCE(contract_type,'')<>'visit') THEN fails := fails || ' ARCHIVE total '; END IF;
  IF pr::text ~ 'DEMO-' THEN fails := fails || ' DEMO leak into ARCHIVE '; END IF;
  IF (miniapp_portfolio('11111111-1111-4111-8111-111111111111','owner',asof)->>'denied')::boolean IS NOT TRUE THEN fails := fails || ' unknown company not denied '; END IF;
  IF miniapp_project(ca, 'DEMO-07', 'owner', asof)->>'reason' <> 'not_found' THEN fails := fails || ' cross-company project leak '; END IF;
  IF (miniapp_portfolio(c,'pm',asof)->>'ok')::boolean IS NOT TRUE OR miniapp_portfolio(c,'pm',asof)::text ~ '"uah"|owner_money|"profit"' THEN fails := fails || ' pm leak '; END IF;
  IF (miniapp_portfolio(c,'guest',asof)->>'denied')::boolean IS NOT TRUE THEN fails := fails || ' unknown role not denied '; END IF;
  rep := rep || jsonb_build_object('archive_total', pr->'data'->'projects_summary');
  IF fails <> '' THEN RAISE EXCEPTION 'REHEARSAL FAIL: % || %', fails, rep; END IF;
  RAISE EXCEPTION 'REHEARSAL OK: %', rep;
END $r$;
