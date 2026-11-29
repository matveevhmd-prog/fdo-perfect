-- Міграція archi_morning_brief_v4_swap (застосовано 29.11.2026; створення v4 — 2026-11-29_archi_morning_brief_v4_rework_no_limit.sql)
ALTER FUNCTION public.archi_morning_brief(uuid, date) RENAME TO archi_morning_brief_pre_v4;
ALTER FUNCTION public.archi_morning_brief_v4(uuid, date) RENAME TO archi_morning_brief;
