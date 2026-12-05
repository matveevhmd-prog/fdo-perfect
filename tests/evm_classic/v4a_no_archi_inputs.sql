-- V4(а): визначення функцій і в'ю evm_* не містять входів і назв Archi. Лише SELECT. Критерій: archi_hit = false у кожному рядку.
WITH defs AS (
  SELECT p.proname n, pg_get_functiondef(p.oid) d FROM pg_proc p JOIN pg_namespace s ON s.oid=p.pronamespace
   WHERE s.nspname='public' AND p.proname LIKE 'evm%' AND p.prokind='f'
  UNION ALL SELECT viewname, definition FROM pg_views WHERE schemaname='public' AND viewname LIKE 'evm%')
SELECT n, d ~* 'pct_complete|earned_value_contract|готовність_pct|archi_thresholds|ev_classic_evm|cpi_classic_evm|wr_weekly_snapshots|percent_execution|archi_|company_thresholds' AS archi_hit FROM defs;
