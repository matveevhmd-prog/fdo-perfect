-- WD.13 · пакет A (НЕ ЗАСТОСОВАНО — лише після «так» власника): поле performer_code у time_log.
-- Рішення власника 03.12.2026: 35 виконавців = нове поле performer_code; колонка «виконавець» лишається РОЛЛЮ (ключ ставки rates.posada).
-- Нова сутність дозволена (п. 14, 49). Роль виводиться з префікса коду: ARJ-01…10 (архітектор юніор), ARS-01…05 (сеньйор), ARM-01…03 (мідл),
-- GK-01…08 (головний конструктор), GIP-01…04 (ГІП), GAP-01 (ГАП), PM-01…04 (керівник проекту): 10+5+3+8+4+1+4 = 35.
-- Розподіл по ролях підібрав штаб 03.12.2026 за live-симуляцією: мінімум місяце-виконавців понад 160 год.
-- Алгоритм: у межах (роль, статус, місяць) рядки сортуються за годинами за спаданням і розкладаються на осіб «змійкою» (1..n, n..1): години між особами балансуються.
-- Backfill детермінований, годин не змінює; тригер archi_recalc_time вимикається на час UPDATE (перерахунок не потрібен) і вмикається в тій самій транзакції.
-- Відкат: sql/2026-12-03_wd13_a_performer_code_rollback.sql
ALTER TABLE public.time_log ADD COLUMN IF NOT EXISTS performer_code text;
COMMENT ON COLUMN public.time_log.performer_code IS 'Код виконавця (людини). Роль — у колонці "виконавець" (ключ ставки rates.posada). WD.13, 03.12.2026.';
ALTER TABLE public.time_log DISABLE TRIGGER archi_recalc_time;
WITH n(role, pfx, cnt) AS (VALUES ('Архітектор (юніор)','ARJ',10),('Архітектор (сеньйор)','ARS',5),('Архітектор (мідл)','ARM',3),('Головний конструктор','GK',8),('ГІП','GIP',4),('ГАП','GAP',1),('Керівник проекту','PM',4)),
     r AS (SELECT t.id, t."виконавець" AS role,
                  row_number() OVER (PARTITION BY t."виконавець", t."статус", date_trunc('month', t."дата") ORDER BY t."години" DESC, t.id) AS rn
             FROM public.time_log t WHERE t.performer_code IS NULL),
     c AS (SELECT r.id, n.pfx, (1 + CASE WHEN ((r.rn-1)/n.cnt)%2 = 0 THEN (r.rn-1)%n.cnt ELSE n.cnt-1-(r.rn-1)%n.cnt END) AS p FROM r JOIN n ON n.role = r.role)
UPDATE public.time_log t SET performer_code = c.pfx || '-' || lpad(c.p::text, 2, '0') FROM c WHERE t.id = c.id;
ALTER TABLE public.time_log ENABLE TRIGGER archi_recalc_time;
