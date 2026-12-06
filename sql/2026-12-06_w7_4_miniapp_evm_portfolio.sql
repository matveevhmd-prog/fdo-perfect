-- W7.4 / W6.6: шар даних сторінки «EVM (класичний)» портфельного рівня Mini App. СТАТУС: ЗАСТОСОВАНО 06.12.2026 за «так» власника (apply_migration w7_4_miniapp_evm_portfolio).
-- Відкат: sql/2026-12-06_w7_4_miniapp_evm_portfolio_rollback.sql. Репетиція: tests/evm_classic/v8_portfolio_rehearsal.sql (виконується, завжди відкочується).
-- Макет і рішення власника 05.12.2026: EAC портфеля = Σ EAC проєктів; проєкти без базового плану виключаються з сум («враховано N з M»); список проєктів розгорнутий, за CPI від меншого.
-- Формули — K-01…K-12 (FORMULAS §9, розділ «Портфель»): суми BAC, PV, EV, AC; CV = EV − AC; SV = EV − PV; CPI, SPI, TCPI — evm_classic_indices на сумах; EAC = Σ EAC проєктів; ETC = EAC − AC; VAC = BAC − EAC.
-- Якщо в хоч одному врахованому проєкті EAC не визначено (EV = 0), EAC, ETC і VAC портфеля = NULL з приміткою (не заниження суми).
-- Договори АН (contract_type='visit') не входять (п. 16). Назви лише класичні, кольорів немає (п. 8, 14, D8). executor: суми й vac не повертаються, індекси лишаються (п. 39, 58).
-- Статусна дата D7 — остання завершена неділя (п. 34); as_of = «Дані оновлено» (F-28, максимум data_updated_at проєктів зі стадіями).
CREATE OR REPLACE FUNCTION public.miniapp_evm_portfolio(p_company uuid, p_role text DEFAULT 'owner',
  p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'))::date)
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO 'public' AS $f$
DECLARE
  v_money boolean; v_t date; v_upd date; s record; ix record; v_vals jsonb; v_proj jsonb; v_notes jsonb := '[]'::jsonb;
  v_eac numeric; v_etc numeric; v_vac numeric;
BEGIN
  IF p_role IN ('owner','operator','pm') THEN v_money := true; ELSIF p_role = 'executor' THEN v_money := false;
  ELSE RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'role'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.companies c WHERE c.company_id = p_company) THEN
    RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'access');
  END IF;
  v_t := (p_asof - 1) - extract(dow FROM (p_asof - 1))::int;
  SELECT (max(m.data_updated_at) AT TIME ZONE 'Europe/Kyiv')::date INTO v_upd
    FROM public.project_metrics m WHERE m.company_id = p_company AND COALESCE(m.contract_type, 'stages') = 'stages';

  SELECT count(*) AS total, count(*) FILTER (WHERE e.has_baseline) AS counted,
         sum(e.bac) AS bac, sum(e.pv) AS pv, sum(e.ev) AS ev, sum(e.ac) AS ac, sum(e.eac) AS eac,
         COALESCE(bool_or(e.has_baseline AND e.eac IS NULL), false) AS eac_null
    INTO s FROM public.evm_classic_at(p_company, NULL, v_t) e;

  IF s.counted = 0 THEN
    RETURN jsonb_build_object('schema','miniapp/1','page','evm_portfolio','role',p_role,'company_id',p_company,'project_id',NULL,
      'as_of', v_upd, 'ok', true,
      'data', jsonb_build_object('has_baseline', false, 'as_of_status', v_t, 'projects_total', s.total, 'projects_counted', 0, 'note', 'Базовий план не заданий'));
  END IF;

  SELECT * INTO ix FROM public.evm_classic_indices(s.bac, s.pv, s.ev, s.ac);
  IF NOT s.eac_null THEN v_eac := s.eac; v_etc := s.eac - s.ac; v_vac := s.bac - s.eac; END IF;

  v_vals := jsonb_build_object('cpi', round(ix.cpi, 3), 'spi', round(ix.spi, 3), 'tcpi', round(ix.tcpi, 3));
  IF v_money THEN
    v_vals := v_vals || jsonb_build_object('bac', round(s.bac, 0), 'pv', round(s.pv, 0), 'ev', round(s.ev, 0), 'ac', round(s.ac, 0),
      'cv', round(s.ev - s.ac, 0), 'sv', round(s.ev - s.pv, 0), 'eac', round(v_eac, 0), 'etc', round(v_etc, 0), 'vac', round(v_vac, 0));
  END IF;
  IF s.eac_null THEN v_notes := v_notes || jsonb_build_array(jsonb_build_object('k', 'eac', 'text', 'EAC не визначено: у частини проєктів жодного пакета не видано')); END IF;
  IF ix.tcpi IS NULL THEN v_notes := v_notes || jsonb_build_array(jsonb_build_object('k', 'tcpi', 'text', 'бюджет вичерпано')); END IF;

  SELECT COALESCE(jsonb_agg(
           CASE WHEN v_money THEN jsonb_build_object('id', e.project_id, 'has_baseline', e.has_baseline, 'cpi', round(e.cpi, 3), 'spi', round(e.spi, 3), 'vac', round(e.vac, 0))
                ELSE jsonb_build_object('id', e.project_id, 'has_baseline', e.has_baseline, 'cpi', round(e.cpi, 3), 'spi', round(e.spi, 3)) END
           ORDER BY e.has_baseline DESC, e.cpi NULLS LAST, e.project_id), '[]'::jsonb)
    INTO v_proj FROM public.evm_classic_at(p_company, NULL, v_t) e;

  RETURN jsonb_build_object('schema','miniapp/1','page','evm_portfolio','role',p_role,'company_id',p_company,'project_id',NULL,
    'as_of', v_upd, 'ok', true,
    'data', jsonb_build_object('has_baseline', true, 'as_of_status', v_t, 'projects_total', s.total, 'projects_counted', s.counted,
      'unit', 'uah', 'values', v_vals, 'projects', v_proj, 'notes', v_notes));
END
$f$;
