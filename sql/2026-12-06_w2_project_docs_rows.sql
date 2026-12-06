-- W2 (06.12.2026, Штаб-4 · Вик-4.1): картка проєкту — рядки «Договір» і «Додаткові угоди, N» (CLAUDE.md п. 41, 53, 57; власник 06.12.2026).
-- Джерела: project_documents (doc_type 'contract' / 'addendum'), contract_addenda, запасне — project_metrics.contract_file_url (договір, що вже лежить у проєкті).
-- Замінює ключі documents.contract_url / addenda_url (§274) структурою documents.contract + documents.addenda (N документів). Лише ролі з грошима (гілка v_money, п. 60: режим owner).
-- Порожній стан: contract = null, addenda = {count: 0, items: []} — фронтенд показує «не додано».
-- Відкат: sql/2026-12-06_w2_project_docs_rows_rollback.sql
CREATE OR REPLACE FUNCTION public.miniapp_project_documents(p_company uuid, p_project text, p_contract_fallback text DEFAULT NULL)
RETURNS jsonb
LANGUAGE sql
STABLE
SET search_path TO 'public'
AS $function$
  SELECT jsonb_build_object(
    'contract', coalesce((
      SELECT jsonb_build_object('title', d.title, 'url', d.url, 'signed_date', d.signed_date, 'status', d.status)
        FROM project_documents d
       WHERE d.company_id = p_company AND d.project_id = p_project AND d.doc_type = 'contract' AND d.status <> 'cancelled'
       ORDER BY d.signed_date DESC NULLS LAST, d.id DESC LIMIT 1),
      CASE WHEN p_contract_fallback IS NOT NULL THEN jsonb_build_object('title', 'Договір', 'url', p_contract_fallback, 'signed_date', NULL, 'status', NULL) END),
    'addenda', jsonb_build_object(
      'count', (SELECT count(*) FROM contract_addenda a WHERE a.company_id = p_company AND a.project_id = p_project),
      'items', coalesce((
        SELECT jsonb_agg(jsonb_build_object(
                 'id', a.id, 'number', a.number, 'agreement_date', a.agreement_date, 'description', a.description, 'status', a.status,
                 'url', coalesce(a.file_url, (SELECT d.url FROM project_documents d
                                               WHERE d.company_id = a.company_id AND d.project_id = a.project_id
                                                 AND d.addendum_id = a.id AND d.doc_type = 'addendum' AND d.status <> 'cancelled'
                                               ORDER BY d.id DESC LIMIT 1)))
               ORDER BY a.agreement_date DESC NULLS LAST, a.id DESC)
          FROM contract_addenda a WHERE a.company_id = p_company AND a.project_id = p_project), '[]'::jsonb)))
$function$;
COMMENT ON FUNCTION public.miniapp_project_documents(uuid, text, text) IS 'W2, п. 41: договір і додаткові угоди для картки проєкту (лише ролі з грошима); лише читання';

DO $do$
DECLARE d text; n text;
BEGIN
  d := pg_get_functiondef('public.miniapp_project(uuid,text,text,date)'::regprocedure);
  n := replace(d,
    '''documents'', jsonb_build_object(''contract_url'', m.contract_file_url, ''addenda_url'', (SELECT a.file_url FROM public.contract_addenda a WHERE a.company_id = p_company AND a.project_id = p_project AND a.file_url IS NOT NULL ORDER BY a.agreement_date DESC NULLS LAST, a.id DESC LIMIT 1))',
    '''documents'', public.miniapp_project_documents(p_company, p_project, m.contract_file_url)');
  IF n = d THEN RAISE EXCEPTION 'anchor not found'; END IF;
  EXECUTE n;
END $do$;
