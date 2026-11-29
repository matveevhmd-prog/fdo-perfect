-- W2.3 / п. 39: вкладка «Кошторис» для ролі executor — лише години, терміни, версії, зміни ТЗ (без грошей).
-- Відкат: sql/2026-11-29_w2_koshtorys_tab_data_executor_rollback.sql
-- Адитивно: нова функція koshtorys_tab_data_exec; у koshtorys_tab_data додається одна гілка на початку (owner/pm/operator — без змін).
CREATE OR REPLACE FUNCTION public.koshtorys_tab_data_exec(p_company uuid, p_project text)
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SET search_path TO 'public'
AS $function$
DECLARE
  cur koshtorys_versions%ROWTYPE;
  pm project_metrics%ROWTYPE;
  t jsonb; stages jsonb; vers jsonb; chg jsonb; adda jsonb;
BEGIN
  SELECT * INTO cur FROM koshtorys_versions
   WHERE company_id = p_company AND project_id = p_project AND status = 'approved'
   ORDER BY version_no DESC LIMIT 1;
  SELECT * INTO pm FROM project_metrics WHERE company_id = p_company AND project_id = p_project;
  IF NOT FOUND OR cur.id IS NULL THEN
    RETURN jsonb_build_object('ok', true, 'project_id', p_project, 'has_version', false, 'role', 'executor');
  END IF;
  t := koshtorys_totals(p_company, cur.id);

  -- Стадії: лише години командних рядків (рядки підрядників без годин і з грошима не віддаються)
  SELECT coalesce(jsonb_agg(jsonb_build_object('stage', s.stage, 'hours', s.hours, 'rows', s.rows) ORDER BY s.ord), '[]'::jsonb)
    INTO stages FROM (
    SELECT x.stage,
           CASE x.stage WHEN 'МБР' THEN 1 WHEN 'ЕП' THEN 2 WHEN 'П' THEN 3 WHEN 'Р' THEN 4 ELSE 5 END AS ord,
           coalesce(sum(x.hours), 0) AS hours,
           jsonb_agg(jsonb_build_object('section', x.section, 'who', x.posada, 'hours', x.hours) ORDER BY x.sort_order, x.id) AS rows
      FROM koshtorys_rows x WHERE x.version_id = cur.id AND x.counterparty IS NULL GROUP BY x.stage) s
   WHERE s.hours <> 0;

  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'version_no', v.version_no, 'status', v.status, 'created_at', v.created_at, 'approved_at', v.approved_at,
           'delta', CASE WHEN pv.id IS NULL THEN NULL
                         ELSE jsonb_build_object('hours', koshtorys_diff(p_company, pv.id, v.id) -> 'delta' -> 'hours') END
         ) ORDER BY v.version_no DESC), '[]'::jsonb) INTO vers
    FROM koshtorys_versions v
    LEFT JOIN LATERAL (SELECT w.id FROM koshtorys_versions w WHERE w.company_id = v.company_id AND w.project_id = v.project_id
                        AND w.version_no < v.version_no AND w.status IN ('approved', 'superseded') ORDER BY w.version_no DESC LIMIT 1) pv ON true
   WHERE v.company_id = p_company AND v.project_id = p_project AND v.status IN ('approved', 'superseded');

  SELECT coalesce(jsonb_agg(jsonb_build_object(
           'id', c.id, 'from_version_id', c.from_version_id, 'to_version_id', c.to_version_id, 'reason', c.reason,
           'delta_hours', c.delta_hours, 'addendum_id', c.addendum_id, 'approved_at', c.approved_at) ORDER BY c.created_at DESC), '[]'::jsonb) INTO chg
    FROM koshtorys_changes c WHERE c.company_id = p_company AND c.project_id = p_project;

  SELECT coalesce(jsonb_agg(jsonb_build_object('id', a.id, 'number', a.number, 'agreement_date', a.agreement_date,
           'description', a.description, 'status', a.status) ORDER BY a.agreement_date DESC NULLS LAST, a.id DESC), '[]'::jsonb) INTO adda
    FROM contract_addenda a WHERE a.company_id = p_company AND a.project_id = p_project;

  RETURN jsonb_build_object(
    'ok', true, 'has_version', true, 'role', 'executor', 'project_id', p_project, 'kind', t ->> 'kind',
    'version', jsonb_build_object('version_no', cur.version_no, 'approved_at', cur.approved_at),
    'data_updated_at', pm.data_updated_at,
    'totals', jsonb_build_object('hours', (t ->> 'hours')::numeric),
    'visit', CASE WHEN t ->> 'kind' = 'visit' THEN jsonb_build_object('visits', cur.visits_count, 'hours', cur.visit_hours) END,
    'stages', stages, 'versions', vers, 'changes', chg, 'addenda', adda);
END
$function$;
COMMENT ON FUNCTION public.koshtorys_tab_data_exec(uuid, text) IS 'W2.3, п. 39: вкладка «Кошторис» для виконавця — без грошових полів; лише читання';

DO $m$
DECLARE d text;
BEGIN
  d := pg_get_functiondef('public.koshtorys_tab_data(uuid,text,text)'::regprocedure);
  IF position('koshtorys_tab_data_exec' in d) = 0 THEN
    IF position(E'BEGIN\n  IF p_role IS NULL' in d) = 0 THEN RAISE EXCEPTION 'якір BEGIN/IF p_role не знайдено'; END IF;
    d := replace(d, E'BEGIN\n  IF p_role IS NULL',
      E'BEGIN\n  IF p_role = ''executor'' THEN\n    RETURN public.koshtorys_tab_data_exec(p_company, p_project);\n  END IF;\n  IF p_role IS NULL');
    EXECUTE d;
  END IF;
END
$m$;
