-- W2 демо-пакет (06.12.2026, власник: «Так»; правило сесії 9, п. 18): договори й додаткові угоди для DEMO-01…10 (без АН).
-- Правила генерації: договір — рядок project_documents (storage 'drive', url = project_metrics.contract_file_url, signed_date = дата першого затвердження Кошториса, п. 41: Кошторис — додаток до договору);
-- ДУ — за сценаріями: DEMO-02 підписана; DEMO-05 підписана + надіслана на підпис; DEMO-07 готується (переробка, п. 45); DEMO-09 відхилена; решта без ДУ (порожній стан).
-- Файлів ДУ немає, тому file_url = NULL (вигаданих посилань не створюємо). Позначка демо: title 'Договір · демо', description 'демо: …'.
-- Відкат: sql/2026-12-06_w2_demo_docs_rollback.sql
INSERT INTO project_documents (company_id, project_id, doc_type, title, storage, url, signed_date, status)
SELECT p.company_id, p.project_id, 'contract', 'Договір · демо', 'drive', p.contract_file_url,
       (SELECT min(v.approved_at)::date FROM koshtorys_versions v WHERE v.company_id = p.company_id AND v.project_id = p.project_id AND v.status IN ('approved','superseded')),
       'signed'
  FROM project_metrics p
 WHERE p.project_id ~ '^DEMO-(0[1-9]|10)$' AND p.contract_file_url IS NOT NULL
   AND NOT EXISTS (SELECT 1 FROM project_documents d WHERE d.company_id = p.company_id AND d.project_id = p.project_id AND d.title = 'Договір · демо');

INSERT INTO contract_addenda (company_id, project_id, number, agreement_date, description, status)
SELECT p.company_id, p.project_id, v.number, v.dt::date, v.descr, v.st
  FROM project_metrics p
  JOIN (VALUES
    ('DEMO-02', 'ДУ-1', '2026-12-01', 'демо: зміна вимог замовника — додатковий обсяг', 'signed'),
    ('DEMO-05', 'ДУ-1', '2026-11-30', 'демо: вихідні дані надано не повністю — коригування строків', 'signed'),
    ('DEMO-05', 'ДУ-2', '2026-12-04', 'демо: зміна вимог замовника — додатковий розділ', 'sent_for_signature'),
    ('DEMO-07', 'ДУ-1', '2026-12-05', 'демо: переробка після зауважень замовника', 'preparing'),
    ('DEMO-09', 'ДУ-1', '2026-12-02', 'демо: зміна обсягу за ініціативою бюро', 'rejected')
  ) AS v(pid, number, dt, descr, st) ON v.pid = p.project_id
ON CONFLICT (company_id, project_id, number) DO NOTHING;
