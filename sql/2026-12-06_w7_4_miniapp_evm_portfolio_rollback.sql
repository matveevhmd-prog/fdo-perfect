-- Відкат W7.4: функцію miniapp_evm_portfolio ніхто не викликає (шлюз і фронтенд не підключені) — видалення безпечне.
DROP FUNCTION IF EXISTS public.miniapp_evm_portfolio(uuid, text, date);
