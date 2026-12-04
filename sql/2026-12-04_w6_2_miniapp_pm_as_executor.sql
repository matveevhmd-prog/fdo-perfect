-- W6.2: роль pm у Mini App бачить як executor, без грошей (власник, 04.12.2026: «так роби 2 та 3 як радишь»; порада — ПМ як виконавець, п. 39).
-- ЗАСТОСОВАНО 04.12.2026 (apply_migration w6_2_miniapp_pm_as_executor). Дельта до sql/2026-12-04_w6_2_miniapp_functions.sql (той файл уже містить результат).
DO $m$
DECLARE d text; sig text;
BEGIN
  FOREACH sig IN ARRAY ARRAY['public.miniapp_portfolio(uuid,text,date)','public.miniapp_project(uuid,text,text,date)'] LOOP
    d := pg_get_functiondef(sig::regprocedure);
    IF position('ELSIF p_role = ''executor'' THEN' in d) = 0 THEN RAISE EXCEPTION 'pattern not found in %', sig; END IF;
    d := replace(d, 'ELSIF p_role = ''executor'' THEN', 'ELSIF p_role IN (''executor'',''pm'') THEN');
    EXECUTE d;
  END LOOP;
END $m$;
-- Відкат: повернути ELSIF p_role = 'executor' THEN (зворотна заміна тим самим способом).
