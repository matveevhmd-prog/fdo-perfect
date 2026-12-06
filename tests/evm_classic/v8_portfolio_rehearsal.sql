-- V8: miniapp_evm_portfolio — суми, індекси, тотожності, порядок, маскування, проєкт без плану, EAC не визначено, доступ, as_of.
-- Репетиція у транзакції, що ЗАВЖДИ скасовується (RAISE EXCEPTION в кінці). Виконувати лише за «так» власника. Результат — 'REHEARSAL OK ...' або 'REHEARSAL FAIL ...'.
DO $do$
DECLARE c1 uuid := '00000000-0000-4000-8000-000000000001'; a1 uuid := '00000000-0000-4000-8000-0000000000a1';
  today date := (now() AT TIME ZONE 'Europe/Kyiv')::date;
  t date := ((now() AT TIME ZONE 'Europe/Kyiv')::date - 1) - extract(dow FROM (((now() AT TIME ZONE 'Europe/Kyiv')::date - 1)))::int;
  o jsonb; ox jsonb; o2 jsonb; o3 jsonb; o4 jsonb; v jsonb; sb numeric; spv numeric; sev numeric; sac numeric; seac numeric; n int; b10 numeric;
  ok boolean := true; chk boolean; res text := ''; money text[] := ARRAY['bac','pv','ev','ac','cv','sv','eac','etc','vac']; upd date;
  prev numeric; bad int;
BEGIN
  o := miniapp_evm_portfolio(c1,'owner',today); v := o->'data'->'values';
  SELECT sum(bac), sum(pv), sum(ev), sum(ac), sum(eac), count(*) INTO sb, spv, sev, sac, seac, n FROM evm_classic_at(c1,NULL,t) WHERE has_baseline;
  chk := (v->>'bac')::numeric = round(sb,0) AND (v->>'pv')::numeric = round(spv,0) AND (v->>'ev')::numeric = round(sev,0) AND (v->>'ac')::numeric = round(sac,0)
     AND (v->>'eac')::numeric = round(seac,0) AND (o->'data'->>'projects_counted')::int = n;
  ok := ok AND chk; res := res || 'A1 суми і Σ EAC проти незалежного розрахунку: '||chk||'; ';
  chk := abs((v->>'cpi')::numeric - sev/sac) < 0.0006 AND abs((v->>'spi')::numeric - sev/spv) < 0.0006 AND abs((v->>'tcpi')::numeric - (sb-sev)/(sb-sac)) < 0.0006;
  ok := ok AND chk; res := res || 'A2 CPI, SPI, TCPI з сум: '||chk||'; ';
  chk := abs((v->>'cv')::numeric - ((v->>'ev')::numeric-(v->>'ac')::numeric)) <= 1 AND abs((v->>'sv')::numeric - ((v->>'ev')::numeric-(v->>'pv')::numeric)) <= 1
     AND abs((v->>'etc')::numeric - ((v->>'eac')::numeric-(v->>'ac')::numeric)) <= 1 AND abs((v->>'vac')::numeric - ((v->>'bac')::numeric-(v->>'eac')::numeric)) <= 1;
  ok := ok AND chk; res := res || 'A3 тотожності CV, SV, ETC, VAC: '||chk||'; ';
  SELECT count(*) INTO bad FROM (SELECT (e->>'cpi')::numeric c, lag((e->>'cpi')::numeric) OVER (ORDER BY ord) p FROM jsonb_array_elements(o->'data'->'projects') WITH ORDINALITY x(e, ord) WHERE (e->>'has_baseline')::boolean) q WHERE p IS NOT NULL AND c < p;
  chk := jsonb_array_length(o->'data'->'projects') = (o->'data'->>'projects_total')::int AND bad = 0;
  ok := ok AND chk; res := res || 'A4 список: N рядків, CPI не спадає: '||chk||'; ';
  ox := miniapp_evm_portfolio(c1,'executor',today);
  chk := NOT ((ox->'data'->'values') ?| money) AND ((ox->'data'->'values') ?& ARRAY['cpi','spi','tcpi'])
     AND NOT EXISTS (SELECT 1 FROM jsonb_array_elements(ox->'data'->'projects') e WHERE e ? 'vac');
  ok := ok AND chk; res := res || 'A5 executor без грошей (і vac у списку): '||chk||'; ';
  chk := NOT (o::text ~* 'tone|yellow|готовність|ефективність|archi');
  ok := ok AND chk; res := res || 'A6 без tone/yellow/назв Archi: '||chk||'; ';
  SELECT (max(data_updated_at) AT TIME ZONE 'Europe/Kyiv')::date INTO upd FROM project_metrics WHERE company_id=c1 AND COALESCE(contract_type,'stages')='stages';
  chk := (o->>'as_of')::date = upd AND (o->'data'->>'as_of_status')::date = t AND t < today;
  ok := ok AND chk; res := res || 'A7 as_of = дата оновлення, as_of_status = '||t||': '||chk||'; ';
  chk := (miniapp_evm_portfolio(c1,'x')->>'reason') = 'role' AND (miniapp_evm_portfolio('00000000-0000-4000-8000-0000000000ff','owner')->>'reason') = 'access';
  ok := ok AND chk; res := res || 'A8 role/access: '||chk||'; ';
  o4 := miniapp_evm_portfolio(a1,'owner',today);
  chk := (o4->'data'->>'has_baseline')::boolean AND (o4->'data'->'values'->'eac') = 'null'::jsonb AND (o4->'data'->'notes')::text LIKE '%"eac"%';
  ok := ok AND chk; res := res || 'A9 EAC не визначено (ARCHIVE, EV=0) → NULL і примітка: '||chk||'; ';
  -- проєкт без плану: DEMO-10 без пакетів
  SELECT bac INTO b10 FROM evm_classic_at(c1,'DEMO-10',t);
  DELETE FROM evm_package_done WHERE package_id IN (SELECT id FROM evm_packages WHERE company_id=c1 AND project_id='DEMO-10');
  DELETE FROM evm_packages WHERE company_id=c1 AND project_id='DEMO-10';
  o2 := miniapp_evm_portfolio(c1,'owner',today);
  chk := (o2->'data'->>'projects_counted')::int = n-1 AND (o2->'data'->>'projects_total')::int = (o->'data'->>'projects_total')::int
     AND (o2->'data'->'projects'->-1->>'id') = 'DEMO-10' AND (o2->'data'->'projects'->-1->>'has_baseline') = 'false'
     AND abs((o2->'data'->'values'->>'bac')::numeric - ((v->>'bac')::numeric - round(b10,0))) <= 1;
  ok := ok AND chk; res := res || 'A10 проєкт без плану виключено з сум, у списку останній: '||chk||'; ';
  DELETE FROM evm_package_done WHERE company_id=c1;
  DELETE FROM evm_packages WHERE company_id=c1;
  o3 := miniapp_evm_portfolio(c1,'owner',today);
  chk := (o3->'data'->>'has_baseline') = 'false' AND o3->'data'->>'note' = 'Базовий план не заданий' AND NOT (o3->'data' ? 'values');
  ok := ok AND chk; res := res || 'A11 жодного плану → «Базовий план не заданий»: '||chk||'; ';
  RAISE EXCEPTION 'REHEARSAL % | %', CASE WHEN ok THEN 'OK' ELSE 'FAIL' END, res;
END $do$;
