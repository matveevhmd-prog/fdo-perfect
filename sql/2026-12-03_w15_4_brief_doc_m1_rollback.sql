-- Відкат M1: прибрати archi_brief_doc і допоміжні функції форматування (споживачів до M3 немає).
DROP FUNCTION IF EXISTS public.archi_brief_doc(uuid, date);
DROP FUNCTION IF EXISTS public.archi_brief_numbers(text);
DROP FUNCTION IF EXISTS public.archi_brief_lines(jsonb[]);
DROP FUNCTION IF EXISTS public.archi_brief_line(text, text, text);
DROP FUNCTION IF EXISTS public.archi_fmt_date(text);
DROP FUNCTION IF EXISTS public.archi_fmt_n1(numeric);
DROP FUNCTION IF EXISTS public.archi_fmt_money(numeric);
DROP FUNCTION IF EXISTS public.archi_fmt_abs(numeric);
