-- W6.2 крок 3: SQL диспетчера шлюзу demo-archi-miniapp-api (вузол Resolve Access And Fetch, n8n workflow JvJkgUArCzHO9pY4). Довідково: живе джерело — workflow; параметри $1 telegram_user_id, $2 page, $3 project_id.
WITH u AS (
  SELECT CASE WHEN ua.company_id IS NOT NULL THEN ua.company_id
              WHEN ua.role = 'operator' THEN (SELECT c.company_id FROM public.companies c ORDER BY c.created_at LIMIT 1) END AS cid,
         ua.role AS role
  FROM public.user_access ua
  WHERE ua.telegram_user_id = NULLIF($1::text, '')::bigint
  ORDER BY (ua.company_id IS NULL) LIMIT 1
), r AS (
  SELECT u.cid, u.role, $2::text AS pg, NULLIF($3::text, '') AS pid FROM (SELECT 1) x LEFT JOIN u ON true
), d AS (
  SELECT r.*,
    CASE
      WHEN r.cid IS NULL THEN jsonb_build_object('ok', false, 'denied', true, 'reason', 'access')
      WHEN r.pg = 'portfolio' THEN public.miniapp_portfolio(r.cid, r.role, NULL)
      WHEN r.pg = 'project' AND r.pid IS NOT NULL THEN public.miniapp_project(r.cid, r.pid, r.role, NULL)
      WHEN r.pg = 'koshtorys' AND r.pid IS NOT NULL THEN
        CASE WHEN r.role IN ('owner','operator','pm') THEN public.koshtorys_tab_data(r.cid, r.pid, r.role)
             WHEN r.role = 'executor' THEN public.koshtorys_tab_data_exec(r.cid, r.pid)
             ELSE jsonb_build_object('ok', false, 'denied', true, 'reason', 'role') END
      WHEN r.pg = 'brief' THEN
        CASE WHEN r.role IN ('owner','operator') THEN public.archi_brief_doc(r.cid, NULL)
             ELSE jsonb_build_object('ok', false, 'denied', true, 'reason', 'role') END
      ELSE jsonb_build_object('ok', false, 'reason', 'bad_request')
    END AS x
  FROM r
)
SELECT CASE
  WHEN jsonb_exists(d.x, 'schema') OR (jsonb_exists(d.x, 'ok') AND (d.x->>'ok') = 'false') THEN d.x
  WHEN d.pg = 'koshtorys' THEN jsonb_build_object('schema','miniapp/1','page','koshtorys','role',d.role,'company_id',d.cid,'project_id',d.pid,'as_of',(d.x->>'data_updated_at')::timestamptz::date,'ok',true,'data',d.x)
  WHEN d.pg = 'brief' THEN jsonb_build_object('schema','miniapp/1','page','brief','role',d.role,'company_id',d.cid,'project_id',NULL,'as_of',d.x#>>'{meta,data_date}','ok',true,'data',d.x)
  ELSE d.x END AS body
FROM d;