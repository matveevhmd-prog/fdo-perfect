-- WD.13 · відкат пакета B: видаляє лише рядки demo_wd13 і повертає старі дати/статуси плану актів.
DELETE FROM public.wr_weekly_snapshots WHERE company_id='00000000-0000-4000-8000-000000000001' AND session_id LIKE 'demo_wd13_%';
DELETE FROM public.time_log  WHERE company_id='00000000-0000-4000-8000-000000000001' AND source='demo_wd13';
DELETE FROM public.money_log WHERE company_id='00000000-0000-4000-8000-000000000001' AND source='demo_wd13';
UPDATE public.payment_schedule ps SET "дата_план" = v.old_d
  FROM (VALUES ('DEMO-02','Р','акт',date '2026-12-11',date '2027-01-15'),('DEMO-03','П','акт',date '2026-10-16',date '2026-12-15'),('DEMO-03','Р','акт',date '2026-11-27',date '2027-02-26'),('DEMO-06','П','акт',date '2026-10-09',date '2026-12-18'),('DEMO-06','Р','акт',date '2026-11-20',date '2027-01-29'),('DEMO-07','П','акт',date '2026-11-06',date '2026-12-18'),('DEMO-07','Р','акт',date '2026-12-25',date '2027-02-12'),('DEMO-09','П','акт',date '2026-11-20',date '2026-12-18'),('DEMO-09','Р','акт',date '2026-12-25',date '2027-02-12'),('DEMO-10','Р','акт',date '2026-12-18',date '2027-01-29'),('DEMO-01','Р','документація',date '2026-12-04',date '2026-12-18'),('DEMO-02','Р','документація',date '2026-11-27',date '2027-01-15'),('DEMO-10','Р','документація',date '2026-12-04',date '2027-01-29')) AS v(project_id, st, ev, old_d, new_d)
 WHERE ps.company_id='00000000-0000-4000-8000-000000000001' AND ps.project_id=v.project_id AND ps."стадія"=v.st AND ps."подія"=v.ev AND ps."дата_план"=v.new_d;
UPDATE public.payment_schedule ps SET "статус_план" = 'заплановано'
  FROM (VALUES ('DEMO-01','П',date '2026-11-06',date '2026-11-20'),('DEMO-02','П',date '2026-10-30',date '2026-11-13'),('DEMO-04','Р',date '2026-11-05',date '2026-11-25'),('DEMO-10','П',date '2026-10-30',date '2026-11-12')) AS v(project_id, st, d_sign, d_pay)
 WHERE ps.company_id='00000000-0000-4000-8000-000000000001' AND ps.project_id=v.project_id AND ps."стадія"=v.st AND ps."подія"='акт';
