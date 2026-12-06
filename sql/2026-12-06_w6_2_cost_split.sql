-- W6.2 (06.12.2026): розбивка «Собівартість» у картці проєкту на «Команда» і «Підрядники» (власник, 06.12.2026: «команда, підрядники»; «так»).
-- Показники наявні: план D-05 (cost_plan_team / cost_plan_subcontract), факт F-02 = команда + оплати субпідряднику, прогноз F-13 = F-02 + F-11 + F-12 (по частинах: F-11 команда, F-12 субпідряд).
-- Різниця = план − прогноз (як у рядку «Собівартість», п. 15). Лише ролі з грошима (рядки додаються у гілці v_money). Відкат: sql/2026-12-06_w6_2_cost_split_rollback.sql.
-- Споживачі miniapp_project: шлюз JvJkgUArCzHO9pY4 і фронтенд (рядки money_table читаються за ключем row).
CREATE OR REPLACE FUNCTION public.miniapp_cost_split(p_company uuid, p_project text)
RETURNS jsonb LANGUAGE sql STABLE SET search_path TO 'public' AS $q$
  WITH m AS (SELECT * FROM project_metrics WHERE company_id = p_company AND project_id = p_project),
  s AS (SELECT COALESCE(sum("сума"), 0) AS paid FROM money_log WHERE company_id = p_company AND project_id = p_project AND "статус" = 'confirmed' AND "тип" = 'оплата_субпідряднику')
  SELECT jsonb_build_array(
    jsonb_build_object('row', 'team', 'label', 'Команда') || public.miniapp_cell(m.cost_plan_team, m.actual_cost - s.paid,
      CASE WHEN m.cost_final_forecast IS NOT NULL THEN m.actual_cost - s.paid + m.money_to_completion_team END,
      CASE WHEN m.cost_final_forecast IS NOT NULL THEN m.cost_plan_team - (m.actual_cost - s.paid + m.money_to_completion_team) END, 'uah', 0),
    jsonb_build_object('row', 'sub', 'label', 'Підрядники') || public.miniapp_cell(m.cost_plan_subcontract, s.paid,
      CASE WHEN m.cost_final_forecast IS NOT NULL THEN s.paid + m.money_to_completion_subcontract END,
      CASE WHEN m.cost_final_forecast IS NOT NULL THEN m.cost_plan_subcontract - (s.paid + m.money_to_completion_subcontract) END, 'uah', 0))
  FROM m CROSS JOIN s;
$q$;

DO $do$
DECLARE d text; n text;
BEGIN
  d := pg_get_functiondef('public.miniapp_project(uuid,text,text,date)'::regprocedure);
  n := replace(d, E'''uah'', 0));\n    hdr := jsonb_build_object(''id'', p_project,', E'''uah'', 0)) || public.miniapp_cost_split(p_company, p_project);\n    hdr := jsonb_build_object(''id'', p_project,');
  IF n = d THEN RAISE EXCEPTION 'anchor not found'; END IF;
  EXECUTE n;
END $do$;
