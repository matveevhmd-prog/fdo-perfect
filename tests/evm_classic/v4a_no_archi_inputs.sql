-- V4(а): визначення функцій і в'ю гілки EVM (evm_*, miniapp_evm) не містять входів і назв Archi. Лише SELECT.
-- Критерій: archi_hit = false у кожному рядку. Archi-функція archi_snapshot_evm (назва історична) до гілки не належить.
WITH defs AS (
  SELECT p.proname n, pg_get_functiondef(p.oid) d FROM pg_proc p JOIN pg_namespace s ON s.oid=p.pronamespace
   WHERE s.nspname='public' AND (p.proname LIKE 'evm\_%' OR p.proname = 'miniapp_evm') AND p.prokind='f'
  UNION ALL SELECT viewname, definition FROM pg_views WHERE schemaname='public' AND viewname LIKE 'evm\_%')
SELECT n, d ~* 'pct_complete|earned_value_contract|earned_value|percent_execution|готовність_pct|archi_thresholds|ev_classic_evm|cpi_classic_evm|wr_weekly_snapshots|archi_|company_thresholds' AS archi_hit FROM defs;
