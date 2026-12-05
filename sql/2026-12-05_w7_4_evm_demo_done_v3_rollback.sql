-- Відкат v3: лише рядки цього пакета.
DELETE FROM public.evm_package_done WHERE confirmed_by = 'demo_0512c' AND source = 'demo';
