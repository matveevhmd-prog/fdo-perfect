-- WD.13 · пакет A (НЕ ЗАСТОСОВАНО — лише після «так» власника): поле performer_code у time_log.
-- Рішення власника 03.12.2026: 35 виконавців = нове поле performer_code; колонка «виконавець» лишається РОЛЛЮ (ключ ставки rates.posada).
-- Нова сутність дозволена (п. 14, 49). Роль виводиться з префікса коду: ARJ-01…14 (архітектор юніор), ARS-01…08 (сеньйор), ARM-01…03 (мідл),
-- GK-01…05 (головний конструктор), GIP-01…03 (ГІП), GAP-01 (ГАП), PM-01 (керівник проекту): 14+8+3+5+3+1+1 = 35. Розподіл — демо-припущення власника 03.12.2026.
-- Backfill: детермінований (hashtext від id і ролі), годин не змінює; тригер archi_recalc_time вимикається на час UPDATE (перерахунок не потрібен) і вмикається в тій самій транзакції.
-- Відкат: sql/2026-12-03_wd13_a_performer_code_rollback.sql
ALTER TABLE public.time_log ADD COLUMN IF NOT EXISTS performer_code text;
COMMENT ON COLUMN public.time_log.performer_code IS 'Код виконавця (людини). Роль — у колонці "виконавець" (ключ ставки rates.posada). WD.13, 03.12.2026.';
ALTER TABLE public.time_log DISABLE TRIGGER archi_recalc_time;
UPDATE public.time_log SET performer_code = (CASE WHEN "виконавець" = 'Архітектор (юніор)' THEN 'ARJ-' || lpad((1 + abs(hashtext(id::text || '|' || "виконавець")) % 14)::text, 2, '0') WHEN "виконавець" = 'Архітектор (сеньйор)' THEN 'ARS-' || lpad((1 + abs(hashtext(id::text || '|' || "виконавець")) % 8)::text, 2, '0') WHEN "виконавець" = 'Архітектор (мідл)' THEN 'ARM-' || lpad((1 + abs(hashtext(id::text || '|' || "виконавець")) % 3)::text, 2, '0') WHEN "виконавець" = 'Головний конструктор' THEN 'GK-' || lpad((1 + abs(hashtext(id::text || '|' || "виконавець")) % 5)::text, 2, '0') WHEN "виконавець" = 'ГІП' THEN 'GIP-' || lpad((1 + abs(hashtext(id::text || '|' || "виконавець")) % 3)::text, 2, '0') WHEN "виконавець" = 'ГАП' THEN 'GAP-' || lpad((1 + abs(hashtext(id::text || '|' || "виконавець")) % 1)::text, 2, '0') WHEN "виконавець" = 'Керівник проекту' THEN 'PM-' || lpad((1 + abs(hashtext(id::text || '|' || "виконавець")) % 1)::text, 2, '0') ELSE 'UNK' END) WHERE performer_code IS NULL;
ALTER TABLE public.time_log ENABLE TRIGGER archi_recalc_time;
