-- Відкат W2.3 executor: прибирає гілку executor з koshtorys_tab_data й видаляє koshtorys_tab_data_exec.
DO $m$
DECLARE d text;
BEGIN
  d := pg_get_functiondef('public.koshtorys_tab_data(uuid,text,text)'::regprocedure);
  d := replace(d, E'  IF p_role = ''executor'' THEN\n    RETURN public.koshtorys_tab_data_exec(p_company, p_project);\n  END IF;\n', '');
  EXECUTE d;
END
$m$;
DROP FUNCTION IF EXISTS public.koshtorys_tab_data_exec(uuid, text);
