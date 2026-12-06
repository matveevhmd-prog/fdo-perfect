# Mini App ARCHI — статичний фронтенд (W6.2, крок 4)

Статичні файли без збірки (ES-модулі, `index.html` + `css/` + `js/`). Дані — лише з шлюзу n8n (`config.json` → `gateway_url`), контракт — `docs/W6_2_JSON_CONTRACT.md`. Дизайн — `docs/W6_5_MINIAPP_DESIGN_FINAL.md`, джерело дошок — `miniapp/design/`.

• Сторінки: Портфель, Проєкт, Кошторис, Брифінг, Чат, RACI (хеш-маршрути `#/portfolio`, `#/project/<id>`, `#/koshtorys/<id>`, `#/brief`, `#/chat`, `#/raci/<id>`, `#/evm`; розділ «EVM (класичний)» — у картці проєкту, окремий запит `page: evm`).
• Правила: формули й колір рахує SQL, фронтенд лише відображає `value` і `tone` (п. 31, 53); без емодзі (п. 52); жовтого немає (п. 15); панель виконавця — 3 пункти (п. 54); гроші виконавцю не приходять з шлюзу (п. 39).
• Роль і `company_id` фронтенд не надсилає — їх бере шлюз з `user_access` за `initData` (контракт §1.1).
• Конфіг: `config.json` — `gateway_url` (порожній → екран «Шлюз даних не налаштовано»), `bot_username` (для переходу з Чату в бот).
• Запит до шлюзу (формат у контракті не визначено): `POST gateway_url`, JSON `{ "schema": "miniapp/1", "page", "project_id"?, "initData" }` (узгоджено зі шлюзом `JvJkgUArCzHO9pY4`, 04.12.2026; вебхук читає `body.initData`).
• Тести: `node miniapp/tests/lint.cjs` (немає захардкоджених чисел, емодзі, yellow); `node miniapp/tests/e2e.cjs [out_dir]` (Playwright 390 px, світла/темна, owner/executor, скріни; шлюз підміняється фікстурами `tests/fixtures/`, їх генерує `make_fixtures.py`). Фікстури — демо-числа макета, лише для тестів (п. 57).
