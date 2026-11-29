-- Відкат W15.4 v4 (§233): повернути попередню функцію (5 дій, без rework-кандидата).
ALTER FUNCTION public.archi_morning_brief(uuid, date) RENAME TO archi_morning_brief_v4;
ALTER FUNCTION public.archi_morning_brief_pre_v4(uuid, date) RENAME TO archi_morning_brief;
