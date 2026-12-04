-- W15.4: РЕПЕТИЦІЯ пакета M1 + M1б + M6 (дизайн v0.4). Виконувати ОДНИМ викликом (неявна транзакція): усе скасовується RAISE EXCEPTION у кінці
-- (як sql/2026-11-26_wd12_capacity_legend.sql). Нічого не лишається в базі; результати SELECT-перевірок — у тексті помилки «REHEARSAL OK: …».
-- M1 — дослівно з sql/2026-12-03_w15_4_brief_doc_m1.sql. M1б і M6 відтворюються тими самими правилами заміни, якими згенеровано файли
--   *_m1b_portfolio_counts.sql і *_m6_collapse.sql (щоб не дублювати 30 КБ тексту).
-- Дата звіту фіксована (as_of 2026-12-02): порівняння з живим брифінгом v6 від 02.12.2026.
-- W15.4 / M1 (дизайн docs/W15_4_BRIEF_DOC_DESIGN.md v0.4): archi_brief_doc — один SQL-документ брифінгу.
-- СТАТУС: ЧЕРНЕТКА, НЕ ЗАСТОСОВАНО до живої бази (стоп п. 55; живий запис — лише за окремим «так» власника).
-- Відкат: sql/2026-12-03_w15_4_brief_doc_m1_rollback.sql. Репетиція: sql/2026-12-03_w15_4_brief_doc_rehearsal.sql.
-- Місце: логіку вибору історій (пріоритет PRI, ліміт 5, умова «горить», колір, групові дії без дублів), яка була в n8n
--   (Build LLM Request / Validate And Render / Add Portfolio Block, v6), перенесено в SQL (п. 31, критерій 10).
-- Джерела подій і порядку: archi_morning_brief_core (v5, без змін) + archi_brief_extras; нових показників і назв немає (п. 14, п. 49).
-- Колір: мінус 🔴 (red), нуль і плюс 🟢 (green), жовтого немає (п. 15); проєкт без різниці прибутку (S-01) — red.

CREATE OR REPLACE FUNCTION public.archi_fmt_abs(n numeric) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT replace(to_char(abs(round(n)), 'FM999,999,999,999,999'), ',', ' ')
$$;
CREATE OR REPLACE FUNCTION public.archi_fmt_money(n numeric) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN round(n) < 0 THEN '−' ELSE '' END || public.archi_fmt_abs(n)
$$;
CREATE OR REPLACE FUNCTION public.archi_fmt_n1(n numeric) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT replace(CASE WHEN round(n, 1) = round(n) THEN round(n)::bigint::text ELSE round(n, 1)::text END, '.', ',')
$$;
CREATE OR REPLACE FUNCTION public.archi_fmt_date(s text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT to_char(left(s, 10)::date, 'DD.MM.YYYY')
$$;
CREATE OR REPLACE FUNCTION public.archi_brief_line(ref text, txt text, color text DEFAULT NULL) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT CASE WHEN txt IS NULL THEN 'null'::jsonb
              WHEN color IS NULL THEN jsonb_build_object('ref', ref, 'text', txt)
              ELSE jsonb_build_object('ref', ref, 'text', txt, 'color', color) END
$$;
CREATE OR REPLACE FUNCTION public.archi_brief_lines(VARIADIC l jsonb[]) RETURNS jsonb LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(jsonb_agg(x), '[]'::jsonb) FROM unnest(l) x WHERE x <> 'null'::jsonb
$$;
CREATE OR REPLACE FUNCTION public.archi_brief_numbers(txt text) RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT COALESCE(array_agg(DISTINCT replace(replace(m[1], ' ', ''), ',', '.')), ARRAY[]::text[])
  FROM regexp_matches(COALESCE(txt, ''), '(\d+(?: \d{3})*(?:[.,]\d+)*)', 'g') m
$$;

CREATE OR REPLACE FUNCTION public.archi_brief_doc(p_company uuid, p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'))::date)
RETURNS jsonb LANGUAGE sql STABLE SET search_path TO 'public' AS $fn$
WITH b AS (SELECT public.archi_morning_brief_core(p_company, p_asof) AS j),
x AS (SELECT public.archi_brief_extras(p_company, p_asof) AS j),
dv AS (
  SELECT d.value AS d, d.ordinality::int AS ord
  FROM b, jsonb_array_elements(b.j->'deviations') WITH ORDINALITY d
),
ev AS (
  SELECT DISTINCT ON (p.value->>'project_id', y.value->>'kind')
         p.value->>'project_id' AS pid, y.value->>'kind' AS kind, y.value->'facts' AS facts,
         y.value->'advices' AS advices, y.value->'advice' AS advice
  FROM b, jsonb_array_elements(b.j->'by_project') p, jsonb_array_elements(p.value->'events') WITH ORDINALITY y
  ORDER BY p.value->>'project_id', y.value->>'kind', y.ordinality
),
cand AS (
  SELECT pid, kind, facts, COALESCE(advices->0, advice) AS adv,
         array_position(ARRAY['rework','burn','blocker','sub_blocked','pm_escalation','client_unpaid','etc_red','rent_below','doc_deadline','forecast_missing'], kind) AS pri
  FROM ev WHERE kind IN ('blocker','sub_blocked','pm_escalation','client_unpaid','etc_red','rent_below','doc_deadline','forecast_missing')
  UNION ALL
  SELECT r.value->>'project_id', 'rework', r.value,
         COALESCE((SELECT e2.advices->0 FROM ev e2 WHERE e2.pid = r.value->>'project_id' AND e2.kind = 'rework'),
                  '{"purpose":"rework","to_role":"ПМ проєкту","action_type":"propose","proposal":true}'::jsonb), 1
  FROM b, jsonb_array_elements(b.j->'rework') r
  UNION ALL
  SELECT t.key, 'burn', t.value, '{"purpose":"burn","to_role":"ПМ проєкту","action_type":"propose","proposal":true}'::jsonb, 2
  FROM x, jsonb_each(x.j->'p10') t
  WHERE (t.value->>'idx')::numeric < 1 AND (t.value->>'hours')::numeric > 0 AND (t.value->>'owner_money_uah')::numeric > 0
),
prim AS (SELECT DISTINCT ON (pid) pid, kind, facts, adv FROM cand ORDER BY pid, pri),
sel AS (
  SELECT row_number() OVER (ORDER BY dv.ord)::int AS rank, dv.d, pr.pid, pr.kind, pr.facts, pr.adv
  FROM dv JOIN prim pr ON pr.pid = dv.d->>'project_id'
  WHERE dv.d->>'group' = 'deviation' AND ((dv.d->>'profit_diff')::numeric < 0 OR pr.kind IN ('blocker','sub_blocked'))
),
top AS (SELECT * FROM sel WHERE rank <= 5),
st AS (
  SELECT t.*,
    (SELECT r FROM jsonb_array_elements(t.d->'rows') r WHERE r->>'id' = 'S-03' LIMIT 1) AS s3,
    (SELECT e.facts FROM ev e WHERE e.pid = t.pid AND e.kind = 'act_due') AS act,
    COALESCE((SELECT e.facts FROM ev e WHERE e.pid = t.pid AND e.kind = 'pm_escalation'),
             (SELECT e.facts FROM ev e WHERE e.pid = t.pid AND e.kind = 'sub_blocked')) AS quote,
    (SELECT e.facts FROM ev e WHERE e.pid = t.pid AND e.kind = 'client_unpaid') AS unpaid,
    x.j->'p10'->t.pid AS p10,
    EXISTS (SELECT 1 FROM jsonb_array_elements(b.j->'rework') r WHERE r->>'project_id' = t.pid) AS has_rework
  FROM top t, x, b
),
sl AS (
  SELECT st.*,
    CASE kind
      WHEN 'rework' THEN 'переробка стадії ' || (facts->>'stage')
      WHEN 'burn' THEN 'команда працює за ваші гроші'
      WHEN 'blocker' THEN 'проєкт стоїть ' || (facts->>'days') || ' дн.'
      WHEN 'sub_blocked' THEN 'субпідрядник блокує роботу'
      WHEN 'pm_escalation' THEN 'ПМ передав питання вам'
      WHEN 'client_unpaid' THEN 'клієнт не оплатив ' || public.archi_fmt_abs((facts->>'unpaid')::numeric) || ' грн'
      WHEN 'etc_red' THEN 'ETC_прогноз більший за ETC_факт'
      WHEN 'doc_deadline' THEN 'дедлайн документації'
      WHEN 'forecast_missing' THEN 'немає прогнозу ПМа'
      ELSE 'прогноз прибутку нижче плану' END AS headline,
    -- Insight: факти головної причини (для rework факти лише в секції «Rework», критерій 9)
    CASE kind
      WHEN 'rework' THEN '[]'::jsonb
      WHEN 'burn' THEN public.archi_brief_lines(
        public.archi_brief_line('P-10', 'Між звітами ' || public.archi_fmt_date(facts->>'prev_week') || ' і ' || public.archi_fmt_date(facts->>'week_start') || ':'),
        public.archi_brief_line('P-10', 'Готовність: +' || public.archi_fmt_n1((facts->>'d_ready_pp')::numeric) || ' п.п.'),
        public.archi_brief_line('P-10', 'Години команди: ' || public.archi_fmt_n1((facts->>'hours')::numeric)),
        public.archi_brief_line('P-10', 'Бюджет приросту ÷ витрати: ' || replace(round((facts->>'idx')::numeric, 2)::text, '.', ',') || ' (план = 1,00)', 'red'))
      WHEN 'blocker' THEN public.archi_brief_lines(
        public.archi_brief_line('S-11', 'Стоїть з ' || public.archi_fmt_date(facts->>'since') || ' (' || (facts->>'days') || ' дн.)'),
        public.archi_brief_line('S-11', 'Причина: ' || (SELECT string_agg(tt, ', ') FROM jsonb_array_elements_text(facts->'types') tt)),
        public.archi_brief_line('CLAUDE п. 9', 'Слова ПМа: «' || (facts->>'need') || '»'))
      WHEN 'pm_escalation' THEN public.archi_brief_lines(
        public.archi_brief_line('CLAUDE п. 9', 'Слова ПМа: «' || (facts->>'quote') || '» (звіт ' || public.archi_fmt_date(facts->>'week_start') || ')'))
      WHEN 'sub_blocked' THEN public.archi_brief_lines(
        public.archi_brief_line('CLAUDE п. 9', 'Слова ПМа: «' || (facts->>'quote') || '» (звіт ' || public.archi_fmt_date(facts->>'week_start') || ')'))
      WHEN 'client_unpaid' THEN public.archi_brief_lines(
        public.archi_brief_line('S-06', 'Виконано: ' || public.archi_fmt_abs((facts->>'executed')::numeric) || ' грн'),
        public.archi_brief_line('S-06', 'Отримано: ' || public.archi_fmt_abs((facts->>'received')::numeric) || ' грн'),
        public.archi_brief_line('S-06', 'Не оплачено: ' || public.archi_fmt_abs((facts->>'unpaid')::numeric) || ' грн (' || (facts->>'pct_contract') || '% ціни)'))
      WHEN 'etc_red' THEN public.archi_brief_lines(
        public.archi_brief_line('S-04', 'ETC_факт: ' || public.archi_fmt_n1((facts->>'etc_fact')::numeric) || ' год'),
        public.archi_brief_line('S-04', 'ETC_прогноз: ' || public.archi_fmt_n1((facts->>'etc_forecast')::numeric) || ' год'))
      WHEN 'rent_below' THEN public.archi_brief_lines(
        public.archi_brief_line('S-02', 'Рентабельність, план: ' || public.archi_fmt_n1((facts->>'plan_pct')::numeric) || '%'),
        public.archi_brief_line('S-02', 'Рентабельність, прогноз: ' || public.archi_fmt_n1((facts->>'forecast_pct')::numeric) || '%'))
      ELSE '[]'::jsonb END
    ||
    CASE WHEN kind NOT IN ('pm_escalation', 'sub_blocked') AND quote IS NOT NULL AND quote->>'quote' IS NOT NULL THEN
      public.archi_brief_lines(public.archi_brief_line('CLAUDE п. 9', 'Слова ПМа: «' || (quote->>'quote') || '» (звіт ' || public.archi_fmt_date(quote->>'week_start') || ')'))
      ELSE '[]'::jsonb END
    ||
    CASE WHEN kind <> 'client_unpaid' AND unpaid IS NOT NULL THEN
      public.archi_brief_lines(public.archi_brief_line('S-06', 'Не оплачено клієнтом: ' || public.archi_fmt_abs((unpaid->>'unpaid')::numeric) || ' грн (' || (unpaid->>'pct_contract') || '% ціни)'))
      ELSE '[]'::jsonb END AS insight,
    -- Impact: різниця прибутку (S-03, P-08) і наслідки
    public.archi_brief_lines(
      public.archi_brief_line('S-03', 'Прибуток, план: ' || public.archi_fmt_money((s3->>'plan')::numeric) || ' грн'),
      public.archi_brief_line('S-03', 'Прибуток, прогноз: ' || public.archi_fmt_money((s3->>'forecast')::numeric) || ' грн'),
      public.archi_brief_line('P-08', 'Різниця: ' || public.archi_fmt_money((s3->>'diff')::numeric) || ' грн', CASE WHEN round((s3->>'diff')::numeric) < 0 THEN 'red' ELSE 'green' END),
      CASE WHEN kind = 'burn' AND (p10->>'owner_money_uah')::numeric > 0
           THEN public.archi_brief_line('P-10', 'За ваші гроші за цей період: ' || public.archi_fmt_abs((p10->>'owner_money_uah')::numeric) || ' грн') ELSE 'null'::jsonb END,
      CASE WHEN act IS NOT NULL THEN public.archi_brief_line('E-06',
             'Акт ' || (act->>'stage') || ': ' || public.archi_fmt_abs((act->>'amount')::numeric) || ' грн, ' ||
             CASE WHEN (act->>'days_to')::int < 0 THEN 'прострочено ' || abs((act->>'days_to')::int) || ' дн. — ' || (act->>'comment')
                  ELSE 'до акта ' || (act->>'days_to') || ' дн.' END)
           ELSE 'null'::jsonb END) AS impact,
    CASE kind
      WHEN 'rework' THEN 'По ' || pid || ' стадію ' || (facts->>'stage') || ' повернено: було ' || public.archi_fmt_n1((facts->>'ready_before')::numeric) || '%, зараз ' || public.archi_fmt_n1((facts->>'ready_now')::numeric) || '%, після повернення ' || public.archi_fmt_n1((facts->>'hours_after')::numeric) || ' год на ' || public.archi_fmt_abs((facts->>'cost_uah')::numeric) || ' грн. Підготуйте два варіанти: Додаткова угода із замовником або за гроші власника. Зателефонуйте мені до наступної наради.'
      WHEN 'burn' THEN 'По ' || pid || ' між звітами ' || public.archi_fmt_date(facts->>'prev_week') || ' і ' || public.archi_fmt_date(facts->>'week_start') || ' команда витратила ' || public.archi_fmt_n1((facts->>'hours')::numeric) || ' год, готовність зросла на ' || public.archi_fmt_n1((facts->>'d_ready_pp')::numeric) || ' п.п. Звірте зауваження з ТЗ: що було в ТЗ, що ні, з пунктом. Підготуйте два варіанти і зателефонуйте мені до наступної наради. Я підтверджу або спростую.'
      WHEN 'blocker' THEN CASE WHEN adv->>'purpose' = 'blocker_customer'
           THEN '— Проєкт ' || pid || ' стоїть ' || (facts->>'days') || E' дн., очікуємо ваше рішення.\n— Прошу назвати дату рішення.'
           ELSE 'Проєкт ' || pid || ' стоїть ' || (facts->>'days') || ' дн. Підготуй два варіанти розблокування з цифрами і зателефонуй мені до наступної наради. Я підтверджу або спростую.' END
      WHEN 'pm_escalation' THEN '— ПМ по ' || pid || ' передав питання: ' || left(facts->>'quote', 120) || E'\n— Що саме потрібно від мене, рішення і дата?'
      WHEN 'sub_blocked' THEN 'У звіті ПМа по ' || pid || ' проблема з підрядником. З’ясуй причину і назви дату рішення. Відповідь до наступної наради.'
      WHEN 'client_unpaid' THEN 'По ' || pid || ' не оплачено ' || public.archi_fmt_abs((facts->>'unpaid')::numeric) || ' грн. З’ясуй причину і назви дату оплати. Відповідь до наступної наради.'
      WHEN 'etc_red' THEN 'По ' || pid || ' ETC_прогноз перевищує ETC_факт. Підготуй причини і два варіанти, як повернути прогноз у межі, та зателефонуй мені до наступної наради.'
      ELSE 'По ' || pid || ' прогноз прибутку нижче плану. Підготуй причини і два варіанти дій та зателефонуй мені до наступної наради. Я підтверджу або спростую.' END AS tpl
  FROM st
),
stories AS (
  SELECT rank, jsonb_build_object(
    'rank', rank, 'project_id', pid, 'primary_kind', kind, 'headline', headline,
    'situation', CASE WHEN kind = 'burn' THEN 'горить' ELSE NULL END,
    'marker', CASE WHEN kind IN ('blocker','sub_blocked') THEN 'blocked' ELSE 'red' END,
    'see_rework', has_rework,
    'insight', insight, 'impact', impact,
    'action', jsonb_build_object('type', adv->>'action_type', 'to_role', adv->>'to_role',
              'proposal', COALESCE((adv->>'proposal')::boolean, false), 'purpose', adv->>'purpose',
              'template_text', tpl,
              'slot', jsonb_build_object('id', 'story-' || rank, 'max_len', 380,
                'allowed_numbers', to_jsonb(public.archi_brief_numbers(
                  replace(headline || ' ' || tpl || ' ' || COALESCE((SELECT string_agg(l->>'text', ' ') FROM jsonb_array_elements(insight || impact) l), ''), pid, ''))))),
    'refs', jsonb_build_array('P-08', 'S-03', 'CLAUDE п. 45', 'CLAUDE п. 54')
  ) AS o
  FROM sl
),
grp AS (
  SELECT a.value AS a FROM b, jsonb_array_elements(b.j->'actions') a WHERE a.value->>'kind' IN ('acts_group', 'reports_group')
),
gacts AS (
  SELECT jsonb_build_object('kind', 'acts_group', 'ref', 'E-06', 'items', z.its, 'count', jsonb_array_length(z.its),
           'total_amount', COALESCE((SELECT sum((i->>'amount')::numeric) FROM jsonb_array_elements(z.its) i), 0),
           'comment', grp.a#>>'{facts,comment}',
           'action', jsonb_build_object('type', 'command', 'to_role', 'ПМ проєкту', 'proposal', false,
             'template_text', 'Колеги, до наступної наради по кожному акту: акт подано замовнику — так чи ні; якщо ні — чого бракує і хто відповідає.' ||
               COALESCE((SELECT E'\n' || string_agg('• ' || (i->>'project_id') || ' · ' || (i->>'stage') || ' · ' || public.archi_fmt_abs((i->>'amount')::numeric) || ' грн · ' || (i->>'days_over') || ' дн.', E'\n') FROM jsonb_array_elements(z.its) i), ''))) AS o
  FROM grp, LATERAL (
    SELECT COALESCE(jsonb_agg(i), '[]'::jsonb) AS its
    FROM jsonb_array_elements(grp.a#>'{facts,items}') i
    WHERE i->>'project_id' NOT IN (SELECT pid FROM top)) z
  WHERE grp.a->>'kind' = 'acts_group' AND jsonb_array_length(z.its) > 0
),
grep AS (
  SELECT jsonb_build_object('kind', 'reports_group', 'ref', 'S-14', 'items', grp.a#>'{facts,items}', 'count', (grp.a#>>'{facts,count}')::int,
           'week_start', grp.a#>>'{facts,week_start}',
           'action', jsonb_build_object('type', 'command', 'to_role', 'ПМ проєкту', 'proposal', false,
             'template_text', 'Колеги, до наступної наради здайте тижневий звіт за тиждень ' || public.archi_fmt_date(grp.a#>>'{facts,week_start}') || ' по проєктах:' ||
               COALESCE((SELECT E'\n' || string_agg('• ' || (i->>'project_id'), E'\n') FROM jsonb_array_elements(grp.a#>'{facts,items}') i), ''))) AS o
  FROM grp WHERE grp.a->>'kind' = 'reports_group'
),
fl AS (
  SELECT f AS flag, count(DISTINCT dv.d->>'project_id') AS n
  FROM dv, jsonb_array_elements_text(dv.d->'flags') f GROUP BY f
)
SELECT d0 || jsonb_build_object('meta', d0->'meta' || jsonb_build_object('doc_hash', md5(d0::text)))
FROM (
  SELECT jsonb_build_object(
    'meta', jsonb_build_object(
      'company_id', p_company, 'as_of', p_asof, 'data_date', left(b.j->>'data_updated_at', 10),
      'last_pm_report', (SELECT max(g->>'week_start') FROM jsonb_array_elements(x.j#>'{report_dates,groups}') g),
      'report_dates', x.j->'report_dates', 'projects_total', (b.j->>'projects_total')::int,
      'doc_version', 1, 'visible_lines_max', 12),
    'counts', jsonb_build_object(
      'groups', (SELECT jsonb_build_object('deviation', count(*) FILTER (WHERE d->>'group' = 'deviation'),
                   'in_plan', count(*) FILTER (WHERE d->>'group' = 'in_plan'), 'no_forecast', count(*) FILTER (WHERE d->>'group' = 'no_forecast')) FROM dv),
      'status', (SELECT jsonb_build_object(
                   'red', count(*) FILTER (WHERE d->>'profit_diff' IS NULL OR round((d->>'profit_diff')::numeric) < 0),
                   'green', count(*) FILTER (WHERE d->>'profit_diff' IS NOT NULL AND round((d->>'profit_diff')::numeric) >= 0)) FROM dv),
      'flags', COALESCE((SELECT jsonb_object_agg(flag, n) FROM fl), '{}'::jsonb)),
    'sections', jsonb_build_array(
      jsonb_build_object('id', 'portfolio', 'collapsed_details', true, 'rows', jsonb_build_array(
        jsonb_build_object('ref', 'P-05', 'label', 'Прибуток', 'plan', x.j#>'{pf,profit_plan}', 'forecast', x.j#>'{pf,profit_forecast}', 'diff', x.j#>'{pf,profit_diff}',
          'color', CASE WHEN round((x.j#>>'{pf,profit_diff}')::numeric) < 0 THEN 'red' ELSE 'green' END),
        jsonb_build_object('ref', 'P-11', 'label', 'Прогноз нижче плану', 'n', x.j#>'{pf,below,n}', 'sum', x.j#>'{pf,below,sum}',
          'color', CASE WHEN round((x.j#>>'{pf,below,sum}')::numeric) < 0 THEN 'red' ELSE 'green' END),
        jsonb_build_object('ref', 'P-11', 'label', 'Прогноз не нижче плану', 'n', x.j#>'{pf,above,n}', 'sum', x.j#>'{pf,above,sum}',
          'color', CASE WHEN round((x.j#>>'{pf,above,sum}')::numeric) < 0 THEN 'red' ELSE 'green' END),
        jsonb_build_object('ref', 'P-07', 'label', 'Рентабельність від контракту', 'forecast_pct', x.j#>'{pf,rent_contract,forecast_pct}', 'plan_pct', x.j#>'{pf,rent_contract,plan_pct}',
          'target_pct', x.j#>'{pf,rent_contract,target_pct}', 'diff_pp', x.j#>'{pf,rent_contract,diff_pp}', 'diff_target_pp', x.j#>'{pf,rent_contract,diff_target_pp}',
          'color_plan', CASE WHEN round((x.j#>>'{pf,rent_contract,diff_pp}')::numeric, 1) < 0 THEN 'red' ELSE 'green' END,
          'color_target', CASE WHEN round((x.j#>>'{pf,rent_contract,diff_target_pp}')::numeric, 1) < 0 THEN 'red' ELSE 'green' END),
        jsonb_build_object('ref', 'P-04', 'label', 'Рентабельність від собівартості', 'forecast_pct', x.j#>'{pf,rent_cost,forecast_pct}', 'plan_pct', x.j#>'{pf,rent_cost,plan_pct}',
          'target_pct', x.j#>'{pf,rent_cost,target_pct}', 'diff_pp', x.j#>'{pf,rent_cost,diff_pp}', 'diff_target_pp', x.j#>'{pf,rent_cost,diff_target_pp}',
          'color_plan', CASE WHEN round((x.j#>>'{pf,rent_cost,diff_pp}')::numeric, 1) < 0 THEN 'red' ELSE 'green' END,
          'color_target', CASE WHEN round((x.j#>>'{pf,rent_cost,diff_target_pp}')::numeric, 1) < 0 THEN 'red' ELSE 'green' END))
        || jsonb_build_object('no_forecast', x.j#>'{pf,no_forecast}')),
      jsonb_build_object('id', 'rework', 'ref', 'RW-01', 'zero', (jsonb_array_length(b.j->'rework') = 0), 'items', b.j->'rework'),
      jsonb_build_object('id', 'projects', 'collapsed', true, 'items', COALESCE((SELECT jsonb_agg(jsonb_build_object(
          'project_id', d->>'project_id', 'group', d->>'group', 'profit_diff', d->'profit_diff',
          'color', CASE WHEN d->>'profit_diff' IS NULL OR round((d->>'profit_diff')::numeric) < 0 THEN 'red' ELSE 'green' END,
          'flags', d->'flags', 'order_key', ord, 'refs', jsonb_build_array('S-03', 'P-08', 'E-06', 'S-01')) ORDER BY ord) FROM dv), '[]'::jsonb)),
      jsonb_build_object('id', 'actions', 'items', COALESCE((SELECT jsonb_agg(o ORDER BY rank) FROM stories), '[]'::jsonb),
        'tail', jsonb_build_object(
          'waiting', COALESCE((SELECT jsonb_agg(jsonb_build_object('project_id', e.pid, 'quote', e.facts->>'quote', 'week_start', e.facts->>'week_start') ORDER BY e.pid)
                               FROM ev e WHERE e.kind = 'pm_escalation' AND e.pid NOT IN (SELECT pid FROM top)), '[]'::jsonb),
          'other', COALESCE((SELECT jsonb_agg(jsonb_build_object('project_id', e.pid, 'quote', e.facts->>'quote', 'week_start', e.facts->>'week_start',
                               'to_role', COALESCE(e.advices->0->>'to_role', 'ПМ проєкту')) ORDER BY e.pid)
                             FROM ev e WHERE e.kind = 'sub_blocked' AND e.pid NOT IN (SELECT pid FROM top)), '[]'::jsonb)))),
    'group_actions', COALESCE((SELECT jsonb_agg(o) FROM (SELECT o FROM gacts UNION ALL SELECT o FROM grep) u), '[]'::jsonb)
  ) AS d0
  FROM b, x
) t;
$fn$;

DO $do$
DECLARE def text; def0 text;
BEGIN
  def0 := pg_get_functiondef('public.archi_portfolio_cards(uuid,date)'::regprocedure); def := def0;
  def := replace(def, $q$'counts', (SELECT jsonb_build_object('red', count(*) FILTER (WHERE status='red'), 'yellow', count(*) FILTER (WHERE status='yellow'), 'green', count(*) FILTER (WHERE status='green'), 'blocked', count(*) FILTER (WHERE blocked)) FROM r),$q$, $q$'counts', (SELECT jsonb_build_object('red', count(*) FILTER (WHERE no_fc OR round(pf - pp) < 0), 'yellow', 0, 'green', count(*) - count(*) FILTER (WHERE no_fc OR round(pf - pp) < 0), 'blocked', count(*) FILTER (WHERE blocked), 'status', jsonb_build_object('red', count(*) FILTER (WHERE no_fc OR round(pf - pp) < 0), 'green', count(*) - count(*) FILTER (WHERE no_fc OR round(pf - pp) < 0)), 'flags', jsonb_build_object('blocked', count(*) FILTER (WHERE blocked))) FROM r),$q$);
  def := replace(def, $q$'volume', CASE WHEN h.gap_sum > 0 THEN 'yellow' ELSE 'green' END$q$, $q$'volume', CASE WHEN h.gap_sum > 0 THEN 'red' ELSE 'green' END$q$);
  IF def = def0 THEN RAISE EXCEPTION 'M1б: заміна не спрацювала'; END IF;
  EXECUTE def;
END $do$;

CREATE TEMP TABLE rh(k text, v text) ON COMMIT DROP;
DO $do$
DECLARE c uuid := '00000000-0000-4000-8000-000000000001'; d jsonb; pc jsonb; tot int; ids text[]; n int; bad int;
BEGIN
  d := public.archi_brief_doc(c, date '2026-12-02');
  SELECT count(*) INTO tot FROM public.project_metrics WHERE company_id = c AND COALESCE(contract_type, 'stages') = 'stages';
  IF (d#>>'{meta,projects_total}')::int <> tot THEN RAISE EXCEPTION 'FAIL projects_total % <> %', d#>>'{meta,projects_total}', tot; END IF;
  IF (SELECT sum(value::int) FROM jsonb_each_text(d#>'{counts,groups}')) <> tot THEN RAISE EXCEPTION 'FAIL groups sum'; END IF;
  IF (d#>>'{counts,status,red}')::int + (d#>>'{counts,status,green}')::int <> tot THEN RAISE EXCEPTION 'FAIL status sum'; END IF;
  IF d::text LIKE '%🟡%' THEN RAISE EXCEPTION 'FAIL yellow emoji in doc'; END IF;
  IF jsonb_path_exists(d, '$.**.color ? (@ != "red" && @ != "green")') THEN RAISE EXCEPTION 'FAIL colour outside red/green'; END IF;
  IF (SELECT array_agg(s->>'id' ORDER BY o) FROM jsonb_array_elements(d->'sections') WITH ORDINALITY t(s, o)) <> ARRAY['portfolio','rework','projects','actions'] THEN RAISE EXCEPTION 'FAIL section order'; END IF;
  SELECT array_agg(x->>'project_id' ORDER BY (x->>'rank')::int) INTO ids FROM jsonb_array_elements((SELECT s->'items' FROM jsonb_array_elements(d->'sections') s WHERE s->>'id' = 'actions')) x;
  n := COALESCE(array_length(ids, 1), 0);
  IF n > 5 THEN RAISE EXCEPTION 'FAIL more than 5 stories'; END IF;
  IF n <> (SELECT count(DISTINCT p) FROM unnest(ids) p) THEN RAISE EXCEPTION 'FAIL duplicate project story'; END IF;
  SELECT count(*) INTO bad FROM jsonb_array_elements((SELECT s->'items' FROM jsonb_array_elements(d->'sections') s WHERE s->>'id' = 'actions')) x
   WHERE x#>>'{action,type}' NOT IN ('command','propose','call') OR x#>>'{action,to_role}' = 'Фіндиректор' OR COALESCE(x#>>'{action,template_text}', '') = ''
      OR jsonb_array_length(x->'insight') + jsonb_array_length(x->'impact') = 0;
  IF bad > 0 THEN RAISE EXCEPTION 'FAIL % stories with bad action/lines', bad; END IF;
  SELECT count(*) INTO bad FROM jsonb_array_elements(d->'group_actions') g, jsonb_array_elements(g->'items') i WHERE g->>'kind' = 'acts_group' AND i->>'project_id' = ANY (ids);
  IF bad > 0 THEN RAISE EXCEPTION 'FAIL acts_group repeats story projects'; END IF;
  IF (SELECT jsonb_array_length(s->'items') FROM jsonb_array_elements(d->'sections') s WHERE s->>'id' = 'projects') <> tot THEN RAISE EXCEPTION 'FAIL projects list size'; END IF;
  IF length(d#>>'{meta,doc_hash}') <> 32 THEN RAISE EXCEPTION 'FAIL doc_hash'; END IF;
  IF public.archi_fmt_money(-217360) <> '−217 360' OR public.archi_fmt_n1(130.5) <> '130,5' OR public.archi_fmt_n1(100) <> '100' OR public.archi_fmt_abs(3049200) <> '3 049 200' THEN RAISE EXCEPTION 'FAIL format helpers'; END IF;
  pc := public.archi_portfolio_cards(c);
  IF (pc#>>'{counts,red}')::int + (pc#>>'{counts,green}')::int <> tot OR (pc#>>'{counts,yellow}')::int <> 0 THEN RAISE EXCEPTION 'FAIL portfolio_cards counts %', pc->'counts'; END IF;
  IF (pc->'hero')::text LIKE '%yellow%' THEN RAISE EXCEPTION 'FAIL hero yellow'; END IF;
  INSERT INTO rh VALUES ('projects_total', tot::text), ('doc.counts', (d->'counts')::text), ('portfolio_cards.counts', (pc->'counts')::text),
    ('story_projects', array_to_string(ids, ',')), ('doc_hash', d#>>'{meta,doc_hash}'), ('group_actions', COALESCE((SELECT string_agg(g->>'kind' || ':' || (g->>'count'), ',') FROM jsonb_array_elements(d->'group_actions') g), '')),
    ('story1', ((SELECT s->'items'->0 FROM jsonb_array_elements(d->'sections') s WHERE s->>'id' = 'actions'))::text);
END $do$;

INSERT INTO rh VALUES ('card_facts_md5_before', md5(public.archi_card_facts('00000000-0000-4000-8000-000000000001')::text));

DO $do$
DECLARE def text;
BEGIN
  def := pg_get_functiondef('public.archi_card_facts(uuid)'::regprocedure);
  IF position('public.archi_morning_brief(' in def) = 0 THEN RAISE EXCEPTION 'M6: card_facts без очікуваного виклику'; END IF;
  ALTER FUNCTION public.archi_morning_brief_core(uuid, date) RENAME TO archi_brief_events;
  ALTER FUNCTION public.archi_brief_extras(uuid, date) RENAME TO archi_brief_portfolio;
  EXECUTE replace(def, 'public.archi_morning_brief(', 'public.archi_brief_events(');
  EXECUTE replace(replace(pg_get_functiondef('public.archi_brief_doc(uuid,date)'::regprocedure), 'archi_morning_brief_core', 'archi_brief_events'), 'archi_brief_extras', 'archi_brief_portfolio');
  DROP FUNCTION public.archi_morning_brief(uuid, date);
  DROP FUNCTION public.archi_morning_brief_pre_b28(uuid, date);
  DROP FUNCTION public.archi_morning_brief_pre_v3(uuid, date);
  DROP FUNCTION public.archi_morning_brief_pre_v4(uuid, date);
  DROP FUNCTION public.archi_morning_brief_pre_v5(uuid, date);
END $do$;

DO $do$
DECLARE c uuid := '00000000-0000-4000-8000-000000000001'; d2 jsonb; hs text;
BEGIN
  d2 := public.archi_brief_doc(c, date '2026-12-02');
  SELECT v INTO hs FROM rh WHERE k = 'doc_hash';
  IF d2#>>'{meta,doc_hash}' <> hs THEN RAISE EXCEPTION 'FAIL M6 changed the document (hash % <> %)', d2#>>'{meta,doc_hash}', hs; END IF;
  IF public.archi_card_facts(c) IS NULL THEN RAISE EXCEPTION 'FAIL archi_card_facts after M6'; END IF;
  IF md5(public.archi_card_facts(c)::text) <> (SELECT v FROM rh WHERE k = 'card_facts_md5_before') THEN RAISE EXCEPTION 'FAIL archi_card_facts output changed after M6'; END IF;
  IF to_regprocedure('public.archi_morning_brief(uuid,date)') IS NOT NULL OR to_regprocedure('public.archi_morning_brief_pre_v5(uuid,date)') IS NOT NULL
     OR to_regprocedure('public.archi_brief_events(uuid,date)') IS NULL THEN RAISE EXCEPTION 'FAIL M6 function set'; END IF;
  RAISE EXCEPTION 'REHEARSAL OK (усе скасовано): %', (SELECT string_agg(k || ' = ' || v, E'\n') FROM rh);
END $do$;
