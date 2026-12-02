-- W15.4 v6: обгортка. Старі ключі = archi_morning_brief_core (v5) без змін; нові (pf, report_dates, p10) з archi_brief_extras.
ALTER FUNCTION public.archi_morning_brief(uuid, date) RENAME TO archi_morning_brief_core;
CREATE FUNCTION public.archi_morning_brief(p_company uuid, p_asof date DEFAULT ((now() AT TIME ZONE 'Europe/Kyiv'::text))::date)
RETURNS jsonb LANGUAGE sql STABLE SET search_path TO 'public' AS $$
  SELECT public.archi_morning_brief_core(p_company, p_asof) || public.archi_brief_extras(p_company, p_asof);
$$;
