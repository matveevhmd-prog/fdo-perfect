-- W7.4 / W6.4: шар даних вкладки «EVM (класичний)» Mini App. СТАТУС: ЗАСТОСОВАНО 05.12.2026 за «так» власника (apply_migration w7_4_miniapp_evm).
-- Відкат: sql/2026-12-05_w7_4_miniapp_evm_rollback.sql. Репетиція: tests/evm_classic/v4b_v5_rehearsal.sql (виконується, завжди відкочується).
-- Контракт: docs/W6_2_JSON_CONTRACT.md §11. Лише новий об'єкт; наявні функції не змінюються.
-- Назви: лише класичні (BAC…TCPI), без суфіксів і назв Archi (п. 14). Кольорів немає (D8, п. 8): ключа tone у виході нема.
-- Статусна дата: D7 — ОСТАННЯ ЗАВЕРШЕНА неділя (Europe/Kyiv) перед p_asof, одна для PV, EV, AC (рішення власника 05.12.2026: «Останню»); підпис «станом на» = as_of_status.
-- as_of у конверті = «Дані оновлено» (F-28, project_metrics.data_updated_at у Києві, контракт §1.1), не статусна дата.
-- Немає базового плану (D9): has_baseline=false, ключів показників немає (не 0, не null).
-- executor (п. 39): суми в грошах не повертаються як ключі (bac, pv, ev, ac, cv, sv, eac, etc, vac); індекси cpi, spi, tcpi лишаються. [Припущення — питання власнику №2.]
-- Договір АН (contract_type='visit') не входить (п. 16) → denied/not_applicable.
CREATE OR REPLACE FUNCTION public.miniapp_evm(p_company uuid, p_project text, p_role text DEFAULT 'owner',
  p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'))::date)
 RETURNS jsonb LANGUAGE plpgsql STABLE SET search_path TO 'public' AS $f$
DECLARE
  v_money boolean; v_ct text; v_t date; v_upd date; e record; v_src text; v_vals jsonb; v_notes jsonb := '[]'::jsonb;
BEGIN
  IF p_role IN ('owner','operator','pm') THEN v_money := true; ELSIF p_role = 'executor' THEN v_money := false;
  ELSE RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'role'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.companies c WHERE c.company_id = p_company) THEN
    RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'access');
  END IF;
  SELECT COALESCE(m.contract_type, 'stages'), (m.data_updated_at AT TIME ZONE 'Europe/Kyiv')::date INTO v_ct, v_upd FROM public.project_metrics m WHERE m.company_id = p_company AND m.project_id = p_project;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'not_found'); END IF;
  IF v_ct <> 'stages' THEN RETURN jsonb_build_object('ok', false, 'denied', true, 'reason', 'not_applicable'); END IF;

  v_t := (p_asof - 1) - extract(dow FROM (p_asof - 1))::int;
  SELECT * INTO e FROM public.evm_classic_at(p_company, p_project, v_t);
  SELECT string_agg(DISTINCT p.source, ',') INTO v_src FROM public.evm_packages p
   WHERE p.company_id = p_company AND p.project_id = p_project AND p.baseline_no = e.baseline_no;

  IF NOT COALESCE(e.has_baseline, false) THEN
    RETURN jsonb_build_object('schema','miniapp/1','page','evm','role',p_role,'company_id',p_company,'project_id',p_project,
      'as_of', v_upd, 'ok', true,
      'data', jsonb_build_object('has_baseline', false, 'as_of_status', v_t, 'note', 'Базовий план не заданий'));
  END IF;

  v_vals := jsonb_build_object('cpi', round(e.cpi, 3), 'spi', round(e.spi, 3), 'tcpi', round(e.tcpi, 3));
  IF v_money THEN
    v_vals := v_vals || jsonb_build_object('bac', round(e.bac, 0), 'pv', round(e.pv, 0), 'ev', round(e.ev, 0), 'ac', round(e.ac, 0),
      'cv', round(e.cv, 0), 'sv', round(e.sv, 0), 'eac', round(e.eac, 0), 'etc', round(e.etc, 0), 'vac', round(e.vac, 0));
  END IF;
  IF e.tcpi IS NULL THEN v_notes := v_notes || jsonb_build_array(jsonb_build_object('k', 'tcpi', 'text', 'бюджет вичерпано')); END IF;
  IF e.ev = 0 THEN v_notes := v_notes || jsonb_build_array(jsonb_build_object('k', 'ev', 'text', 'жодного пакета не видано')); END IF;

  RETURN jsonb_build_object('schema','miniapp/1','page','evm','role',p_role,'company_id',p_company,'project_id',p_project,
    'as_of', v_upd, 'ok', true,
    'data', jsonb_build_object('has_baseline', true, 'as_of_status', v_t, 'baseline_no', e.baseline_no, 'packages', e.packages,
      'source', v_src, 'unit', 'uah', 'values', v_vals, 'notes', v_notes));
END
$f$;

-- Узгодження в'ю з D7 (остання завершена неділя): раніше +6 від початку поточного тижня (майбутня неділя). Склад і порядок колонок — як у живому в'ю (company_id останнім).
CREATE OR REPLACE VIEW public.evm_classic_today WITH (security_invoker = true) AS
SELECT project_id, as_of, has_baseline, baseline_no, packages, bac, pv, ev, ac, cv, sv, cpi, spi, eac, etc, vac, tcpi, company_id
FROM public.evm_classic_at(NULL::uuid, NULL::text,
  (((now() AT TIME ZONE 'Europe/Kyiv')::date - 1) - extract(dow FROM (((now() AT TIME ZONE 'Europe/Kyiv')::date - 1)))::int));
