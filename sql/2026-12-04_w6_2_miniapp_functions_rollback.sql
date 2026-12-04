-- Відкат W6.2 кроку 2: функції miniapp_* нікому не викликаються (n8n і фронтенд ще не підключені), видалення безпечне. Порядок: спершу залежні.
DROP FUNCTION IF EXISTS public.miniapp_project(uuid, text, text, date);
DROP FUNCTION IF EXISTS public.miniapp_portfolio(uuid, text, date);
DROP FUNCTION IF EXISTS public.miniapp_cell(numeric, numeric, numeric, numeric, text, int);
DROP FUNCTION IF EXISTS public.miniapp_tone(numeric, int);
