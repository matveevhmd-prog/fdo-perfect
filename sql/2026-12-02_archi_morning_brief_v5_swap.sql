-- Міграція archi_morning_brief_v5_swap
ALTER FUNCTION public.archi_morning_brief(uuid, date) RENAME TO archi_morning_brief_pre_v5;
ALTER FUNCTION public.archi_morning_brief_v5(uuid, date) RENAME TO archi_morning_brief;
