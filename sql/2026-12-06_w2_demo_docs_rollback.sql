-- Відкат демо-пакета документів (позначки: title 'Договір · демо', description 'демо: …').
DELETE FROM project_documents WHERE title = 'Договір · демо';
DELETE FROM contract_addenda WHERE description LIKE 'демо: %';
