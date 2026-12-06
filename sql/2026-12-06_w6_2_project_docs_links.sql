-- W6.2 (06.12.2026): на картці проєкту — рядки «Контракт» і «ДУ» = перехід на Диск, де лежать договір і додаткові угоди (п. 41; власник 06.12.2026).
-- Джерело: project_metrics.contract_file_url; ДУ — file_url останньої додаткової угоди (contract_addenda). Лише ролі з грошима (гілка v_money). Відкат: sql/2026-12-06_w6_2_cost_split_rollback.sql відновлює тіло до цієї зміни.
DO $do$
DECLARE d text; n text;
BEGIN
  d := pg_get_functiondef('public.miniapp_project(uuid,text,text,date)'::regprocedure);
  n := replace(d, '''koshtorys_link'', jsonb_build_object(''page'', ''koshtorys'')) ELSE',
    '''koshtorys_link'', jsonb_build_object(''page'', ''koshtorys''), ''documents'', jsonb_build_object(''contract_url'', m.contract_file_url, ''addenda_url'', (SELECT a.file_url FROM public.contract_addenda a WHERE a.company_id = p_company AND a.project_id = p_project AND a.file_url IS NOT NULL ORDER BY a.agreement_date DESC NULLS LAST, a.id DESC LIMIT 1))) ELSE');
  IF n = d THEN RAISE EXCEPTION 'anchor not found'; END IF;
  EXECUTE n;
END $do$;
