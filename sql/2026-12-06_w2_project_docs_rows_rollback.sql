-- Відкат W2 project_docs_rows: повертає ключі documents.contract_url / addenda_url (§274) і прибирає функцію.
DO $do$
DECLARE d text; n text;
BEGIN
  d := pg_get_functiondef('public.miniapp_project(uuid,text,text,date)'::regprocedure);
  n := replace(d, '''documents'', public.miniapp_project_documents(p_company, p_project, m.contract_file_url)',
    '''documents'', jsonb_build_object(''contract_url'', m.contract_file_url, ''addenda_url'', (SELECT a.file_url FROM public.contract_addenda a WHERE a.company_id = p_company AND a.project_id = p_project AND a.file_url IS NOT NULL ORDER BY a.agreement_date DESC NULLS LAST, a.id DESC LIMIT 1))');
  IF n = d THEN RAISE EXCEPTION 'anchor not found'; END IF;
  EXECUTE n;
END $do$;
DROP FUNCTION IF EXISTS public.miniapp_project_documents(uuid, text, text);
