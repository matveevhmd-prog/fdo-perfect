-- W7.4 / V9: демо-факти «видано» v2 (замінює sql/2026-12-05_w7_4_evm_demo_done.sql, власник 05.12.2026: самоаудит, пункт 4 «Так»). ЗАСТОСОВАНО 05.12.2026 (execute_sql: DELETE v1 + INSERT 52 рядки).
-- Причина заміни (live SQL): v1 давав EV = 100% при готовності ПМа 74% / 59% / 58% (DEMO-02, 03, 06) — несумісні історії (п. 18).
-- Правило v2: пакет видано, якщо накопичена частка бюджету пакетів (за planned_finish) ≤ готовності ПМа проєкту (archi_report_today.ready_pm_pct); дата видачі = planned_finish + зсув, але не пізніше 29.11.2026 (остання завершена неділя на момент запису).
-- Зсув, днів: 01 +4, 02 0, 03 +3, 04 0, 05 +10, 06 −3, 07 +2, 08 0, 09 +6, 10 0. Видано: 7, 5, 5, 8, 1, 5, 4, 8, 3, 6 з 8 (разом 52).
-- Позначка: source='demo', confirmed_by='demo_0512b' (п. 18, правило 9). Відкат: sql/2026-12-05_w7_4_evm_demo_done_rollback.sql. Проєкти ARCHIVE не чіпались (п. 49).
DELETE FROM evm_package_done WHERE confirmed_by='demo_0512' AND source='demo';
WITH sc(project_id, delay) AS (VALUES ('DEMO-01',4),('DEMO-02',0),('DEMO-03',3),('DEMO-04',0),('DEMO-05',10),('DEMO-06',-3),('DEMO-07',2),('DEMO-08',0),('DEMO-09',6),('DEMO-10',0)),
rd AS (SELECT project_id, ready_pm_pct rp FROM archi_report_today WHERE company_id='00000000-0000-4000-8000-000000000001'),
p AS (SELECT p.id, p.company_id, p.project_id, p.planned_finish,
   100*sum(p.budget_uah) OVER (PARTITION BY p.project_id ORDER BY p.planned_finish, p.id) / sum(p.budget_uah) OVER (PARTITION BY p.project_id) cum
   FROM evm_packages p WHERE p.company_id='00000000-0000-4000-8000-000000000001' AND p.source='demo')
INSERT INTO evm_package_done(company_id, package_id, event, event_date, source, confirmed_by, evidence)
SELECT p.company_id, p.id, 'done', least(p.planned_finish + sc.delay, date '2026-11-29'), 'demo', 'demo_0512b',
  'демо-сценарій 05.12.2026 v2: пакети видано до готовності ПМа '||round(rd.rp,1)||'%, зсув '||sc.delay||' дн., не пізніше 29.11 (п. 18, правило 9)'
FROM p JOIN sc USING (project_id) JOIN rd USING (project_id) WHERE p.cum <= rd.rp + 0.0001;
