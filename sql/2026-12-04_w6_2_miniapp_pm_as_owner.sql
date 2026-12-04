-- W6.2: роль pm у Mini App має той самий доступ, що власник, з грошима (власник, 04.12.2026: «нехай ПМ має такий самий доступ та бачить все те що й власник»). Замінює sql/2026-12-04_w6_2_miniapp_pm_as_executor.sql.
-- ЗАСТОСОВАНО 04.12.2026 (apply_migration w6_2_miniapp_pm_as_owner). Дельта; sql/2026-12-04_w6_2_miniapp_functions.sql уже містить результат.
DO $m$
DECLARE d text; sig text;
BEGIN
  FOREACH sig IN ARRAY ARRAY['public.miniapp_portfolio(uuid,text,date)','public.miniapp_project(uuid,text,text,date)'] LOOP
    d := pg_get_functiondef(sig::regprocedure);
    IF position('IF p_role IN (''owner'',''operator'') THEN' in d) = 0 OR position('ELSIF p_role IN (''executor'',''pm'') THEN' in d) = 0 THEN RAISE EXCEPTION 'pattern not found in %', sig; END IF;
    d := replace(d, 'IF p_role IN (''owner'',''operator'') THEN', 'IF p_role IN (''owner'',''operator'',''pm'') THEN');
    d := replace(d, 'ELSIF p_role IN (''executor'',''pm'') THEN', 'ELSIF p_role = ''executor'' THEN');
    EXECUTE d;
  END LOOP;
END $m$;
-- Відкат: зворотна заміна тим самим способом (pm → executor).
