-- Відкат демо-фактів W7.4 (v1 і v2): лише рядки цих пакетів.
DELETE FROM public.evm_package_done WHERE confirmed_by IN ('demo_0512', 'demo_0512b') AND source = 'demo';
