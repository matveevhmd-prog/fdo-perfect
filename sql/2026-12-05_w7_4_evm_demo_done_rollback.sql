-- Відкат демо-фактів W7.4: лише рядки цього пакета.
DELETE FROM public.evm_package_done WHERE confirmed_by = 'demo_0512' AND source = 'demo';
