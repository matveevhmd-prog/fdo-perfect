DROP FUNCTION public.archi_morning_brief(uuid, date);
ALTER FUNCTION public.archi_morning_brief_core(uuid, date) RENAME TO archi_morning_brief;
DROP FUNCTION IF EXISTS public.archi_brief_extras(uuid, date);
