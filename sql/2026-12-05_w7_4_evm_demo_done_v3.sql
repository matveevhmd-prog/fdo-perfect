-- W7.4 / V9: демо-факти «видано» v3, DEMO-05 («стоїть»). ЗАСТОСОВАНО 05.12.2026 (execute_sql, +2 рядки) за «так» власника на питання 4 макета портфеля.
-- Причина (live SQL): v2 давав DEMO-05 EV 6,5% при готовності ПМа 23,1% і CPI Archi 0,88 → EVM CPI 0,249, EAC 3,54 млн при BAC 0,88 млн (домінував у портфелі).
-- Звірка з Archi до запису (правило 23д): archi_report_today DEMO-05 ready_pm 23,1%, spent 24,7%, cpi 0,88; видано МБР·ГП (v2) + П·КР + П·ІС = 22,5% бюджету ≤ 23,1%.
-- Результат (live SQL, станом на 29.11.2026): EV 198 408, CPI 0,858, SPI 0,225, EAC 1 026 261, VAC −145 700; V1/V2 14 з 14 без розбіжностей.
-- Позначка: source='demo', confirmed_by='demo_0512c'. Відкат: sql/2026-12-05_w7_4_evm_demo_done_v3_rollback.sql.
INSERT INTO evm_package_done(company_id, package_id, event, event_date, source, confirmed_by, evidence)
SELECT p.company_id, p.id, 'done', p.planned_finish + 10, 'demo', 'demo_0512c',
  'демо-сценарій 05.12.2026 v3: DEMO-05 «стоїть»; видано МБР·ГП, П·КР, П·ІС = 22,5% бюджету ≤ готовності ПМа 23,1%, зсув 10 дн. (п. 18, правило 9, правило 23д)'
FROM evm_packages p WHERE p.company_id='00000000-0000-4000-8000-000000000001' AND p.project_id='DEMO-05' AND p.package_code IN ('П·КР','П·ІС');
