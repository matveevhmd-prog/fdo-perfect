-- СКАСОВАНО v2: застосовано і потім видалено 05.12.2026 (див. sql/2026-12-05_w7_4_evm_demo_done_v2.sql).
-- W7.4 / V9: демо-факти «видано» для DEMO-01…10 (власник 05.12.2026: «і не для одного проєкту, а для решти»). ЗАСТОСОВАНО 05.12.2026 (execute_sql, 63 рядки).
-- Позначка: source='demo', confirmed_by='demo_0512' (п. 18, правило сесії 9). Відкат: sql/2026-12-05_w7_4_evm_demo_done_rollback.sql.
-- Сценарії (видано з 8, зсув відносно planned_finish): 01 (6,+4) 02 (8,0) 03 (8,+3) 04 (7,0) 05 (3,+10 «стоїть») 06 (8,−3 «випереджає») 07 (5,+2) 08 (8,0) 09 (4,+6) 10 (6,0).
-- Пакет видано лише якщо дата ≤ 05.12.2026. Проєкти ARCHIVE (22-24, 24-11, 24-37, 24-52) не чіпались — п. 49 велить їх прибрати.
WITH sc(project_id, n_done, delay) AS (VALUES ('DEMO-01',6,4),('DEMO-02',8,0),('DEMO-03',8,3),('DEMO-04',7,0),('DEMO-05',3,10),('DEMO-06',8,-3),('DEMO-07',5,2),('DEMO-08',8,0),('DEMO-09',4,6),('DEMO-10',6,0)),
r AS (SELECT p.id, p.company_id, p.project_id, sc.n_done, sc.delay, p.planned_finish, row_number() OVER (PARTITION BY p.project_id ORDER BY p.planned_finish, p.id) rn
      FROM evm_packages p JOIN sc USING (project_id) WHERE p.company_id='00000000-0000-4000-8000-000000000001' AND p.source='demo')
INSERT INTO evm_package_done(company_id, package_id, event, event_date, source, confirmed_by, evidence)
SELECT company_id, id, 'done', planned_finish + delay, 'demo', 'demo_0512', 'демо-сценарій 05.12.2026: видано '||n_done||' з 8, зсув '||delay||' дн. (п. 18, правило 9)'
FROM r WHERE rn <= n_done AND planned_finish + delay <= date '2026-12-05';
