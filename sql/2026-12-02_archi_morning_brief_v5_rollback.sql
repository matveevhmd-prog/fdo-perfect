-- Відкат W15.4 v5: повернути v4 (перейменування).
ALTER FUNCTION public.archi_morning_brief(uuid, date) RENAME TO archi_morning_brief_v5;
ALTER FUNCTION public.archi_morning_brief_pre_v5(uuid, date) RENAME TO archi_morning_brief;
