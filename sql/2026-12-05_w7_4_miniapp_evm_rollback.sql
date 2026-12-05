-- Відкат W7.4: функцію miniapp_evm ніхто не викликає (шлюз і фронтенд не підключені) — видалення безпечне.
DROP FUNCTION IF EXISTS public.miniapp_evm(uuid, text, text, date);
