-- V4(б), V5, маскування, ізоляція, контракт as_of: репетиція у транзакції, що ЗАВЖДИ скасовується (RAISE EXCEPTION в кінці). Виконувати лише за «так» власника.
-- Результат — текст помилки 'REHEARSAL OK ...' (усе true) або 'REHEARSAL FAIL ...'. Після запуску: evm_packages, evm_package_done, project_metrics, wr_weekly_snapshots — без змін.
DO $do$
DECLARE c1 uuid := '00000000-0000-4000-8000-000000000001'; a1 uuid := '00000000-0000-4000-8000-0000000000a1';
  today date := (now() AT TIME ZONE 'Europe/Kyiv')::date;
  t date := ((now() AT TIME ZONE 'Europe/Kyiv')::date - 1) - extract(dow FROM (((now() AT TIME ZONE 'Europe/Kyiv')::date - 1)))::int;
  k1 jsonb; k2 jsonb; k3 jsonb; pkg record; j jsonb; jx jsonb; jn jsonb; upd date; ok boolean := true; res text := ''; chk boolean;
  n_snap int; n_pm int; money text[] := ARRAY['bac','pv','ev','ac','cv','sv','eac','etc','vac'];
BEGIN
  SELECT to_jsonb(e) INTO k1 FROM evm_classic_at(c1,'DEMO-01',t) e;
  -- A1: усі джерела оцінки ПМа (Archi) змінюємо — EVM не повинен змінитись
  UPDATE wr_weekly_snapshots SET "готовність_pct" = '{"МБР":99,"ЕП":99,"П":99,"Р":99}'::jsonb, "розбіжність_готовності" = '{}'::jsonb WHERE company_id=c1 AND project_id='DEMO-01';
  GET DIAGNOSTICS n_snap = ROW_COUNT;
  UPDATE project_metrics SET earned_value = 1, earned_value_contract = 1, percent_execution = 99 WHERE company_id=c1 AND project_id='DEMO-01';
  GET DIAGNOSTICS n_pm = ROW_COUNT;
  SELECT to_jsonb(e) INTO k2 FROM evm_classic_at(c1,'DEMO-01',t) e;
  chk := (k1 = k2) AND n_snap > 0 AND n_pm = 1; ok := ok AND chk; res := res || 'A1 змінено знімків '||n_snap||', метрик '||n_pm||', EVM без змін: '||chk||'; ';
  -- A2: чутливість до пакета
  SELECT p.* INTO pkg FROM evm_packages p WHERE p.company_id=c1 AND p.project_id='DEMO-01' AND NOT EXISTS (SELECT 1 FROM evm_package_done d WHERE d.package_id=p.id) ORDER BY budget_uah LIMIT 1;
  INSERT INTO evm_package_done(company_id,package_id,event,event_date,source,confirmed_by) VALUES (c1,pkg.id,'done',t,'demo','rehearsal');
  SELECT to_jsonb(e) INTO k3 FROM evm_classic_at(c1,'DEMO-01',t) e;
  chk := ((k3->>'ev')::numeric - (k1->>'ev')::numeric) = pkg.budget_uah
     AND abs((k3->>'cv')::numeric - ((k3->>'ev')::numeric-(k3->>'ac')::numeric)) < 0.0001
     AND abs((k3->>'eac')::numeric - (k3->>'bac')::numeric/(k3->>'cpi')::numeric) < 0.01;
  ok := ok AND chk; res := res || 'A2 EV зріс на бюджет пакета, CV, EAC за тотожностями: '||chk||'; ';
  -- A3: V5 без плану → NULL, не 0
  DELETE FROM evm_package_done WHERE package_id IN (SELECT id FROM evm_packages WHERE company_id=c1 AND project_id='DEMO-10');
  DELETE FROM evm_packages WHERE company_id=c1 AND project_id='DEMO-10';
  SELECT to_jsonb(e) INTO j FROM evm_classic_at(c1,'DEMO-10',t) e;
  jn := miniapp_evm(c1,'DEMO-10','owner')->'data';
  chk := (j->>'has_baseline') = 'false' AND j->'bac'='null'::jsonb AND j->'pv'='null'::jsonb AND j->'ev'='null'::jsonb AND j->'ac'='null'::jsonb
     AND j->'cpi'='null'::jsonb AND j->'eac'='null'::jsonb AND j->'tcpi'='null'::jsonb AND NOT (jn ? 'values') AND jn->>'note' = 'Базовий план не заданий';
  ok := ok AND chk; res := res || 'A3 без плану: '||chk||'; ';
  -- A4/A5: executor і скан
  j := miniapp_evm(c1,'DEMO-01','executor',today); jx := miniapp_evm(c1,'DEMO-01','owner',today);
  chk := NOT ((j->'data'->'values') ?| money) AND ((j->'data'->'values') ?& ARRAY['cpi','spi','tcpi']) AND ((jx->'data'->'values') ?& money);
  ok := ok AND chk; res := res || 'A4 executor без 9 грошових ключів, індекси є, owner має гроші: '||chk||'; ';
  chk := NOT (jx::text ~* 'tone|yellow|готовність|ефективність|archi');
  ok := ok AND chk; res := res || 'A5 без tone/yellow/назв Archi: '||chk||'; ';
  -- A6/A7: помилки доступу, АН
  chk := (miniapp_evm(a1,'DEMO-01','owner')->>'reason') = 'not_found' AND (miniapp_evm('00000000-0000-4000-8000-0000000000ff','DEMO-01','owner')->>'reason') = 'access'
     AND (miniapp_evm(c1,'DEMO-01','x')->>'reason') = 'role' AND COALESCE((SELECT miniapp_evm(company_id,project_id,'owner')->>'reason' FROM project_metrics WHERE contract_type='visit' LIMIT 1),'') = 'not_applicable';
  ok := ok AND chk; res := res || 'A6/A7 not_found/access/role/not_applicable: '||chk||'; ';
  -- A8: контракт — as_of = дата оновлення даних, статусна дата = остання завершена неділя (< сьогодні, неділя)
  SELECT (data_updated_at AT TIME ZONE 'Europe/Kyiv')::date INTO upd FROM project_metrics WHERE company_id=c1 AND project_id='DEMO-01';
  chk := (jx->>'as_of')::date = upd AND (jx->'data'->>'as_of_status')::date = t AND t < today AND extract(dow FROM t) = 0 AND today - t BETWEEN 1 AND 7;
  ok := ok AND chk; res := res || 'A8 as_of=дата даних ('||upd||'), as_of_status='||t||' (неділя, < сьогодні): '||chk||'; ';
  RAISE EXCEPTION 'REHEARSAL % | %', CASE WHEN ok THEN 'OK' ELSE 'FAIL' END, res;
END $do$;
