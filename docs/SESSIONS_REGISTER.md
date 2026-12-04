# ARCHI — реєстр сесій (штаб)
Версія 1 · 29.11.2026 · веде штаб (`docs/START_PROMPT_HQ.md` v4.1). Мова реєстру — **індекси WBS** з `docs/ROADMAP_TO_RELEASE.md` (W-N.N): вузла, якого немає на карті, у реєстрі бути не може (перевіряє `scripts/check_docs.py`). Вузол зі статусом «в роботі» одночасно записаний лише в одному рядку.

Статуси: `в роботі` · `на перевірці` · `закрито`. Імена: гілка `node/<ID>-<slug>`, назва сесії `[<ID>] …`, тег `node:<ID>`, префікс коміту й PR `[<ID>]`. Записи нижче до 29.11.2026 — відновлені за `git log` і `RELEASE_PLAN`: імена гілок і ID сесії поза цим стандартом.

| Вузол | Сесія | Гілка | Статус | Дата | Результат |
|---|---|---|---|---|---|
| W0.3, W15.4 | `session_01RSwaMTHcewiLaNjBdHbRnQ` | `claude/cto-checkpoint-27-11-2026` | закрито (PR #173 злито 29.11.2026; сама сесія ще `RUNNING`) | 27–29.11.2026 | `CTO_CHECKPOINT_27.11.2026.md`, `…28.11.2026.md`, промпт checkpoint v2.0; `RELEASE_PLAN` §228; n8n Morning Brief `7be5da7d`; `START_PROMPT_HQ` v4.1 |
| W15.4, W6.5 | не відомий | `claude/phase3-line-conclusion` | закрито (PR #174 злито 28.11.2026, `list_pull_requests`) | 28.11.2026 | `RELEASE_PLAN` §226, §227; n8n Morning Brief `c6737c47`; `CLAUDE.md` п. 53 |
| W0.1, W0.2 | `session_01RSwaMSMKNeeN3jGpMz4jQZ` | `node/W0.1-hq-register` | закрито (PR #175 злито 29.11.2026; пілот: `create_session` на глибині 8 відмовив) | 29.11.2026 | реєстр відновлено; теги `node:<ID>` проставлено; W0.2 (розбір 149 гілок) не виконано |
| W0.1 | `session_01RSwaTQtDE1qbdt57n3cQ9` | `node/W0.1-hq-register-2` | в роботі (штаб v4.1, нова сесія, глибина 0) | 29.11.2026 | звірка: n8n core `1e4459ea`, Morning Brief `7be5da7d`, 5 скриптів 0 помилок |
| W15.4 | `session_01RSwaMQq2vvyUsSTJv7X6hX` | `node/W15.4-sql-package` | закрито (заархівовано 03.12.2026; PR #184 закрито без злиття; дизайн PR #187, #188; SQL-пакет M1–M6 у `main`, PR #193, не застосований) | 29.11–03.12.2026 | далі нова сесія: M1–M6 з репетицією, W15.8 валідатор |
| WD.13 | `session_01RSwaMQ8mWFixySpsHTsKWn` | `node/WD.13-applied` | закрито (заархівовано 03.12.2026; A і B застосовано штабом за «так» власника; PR #189, #191, #194) | 03.12.2026 | відкрито: Workload Owner View проти SQL (факт 5 593 проти 5 707,6), Rework брифінгу бере перше повернення (28.09), ⚖️ на DEMO-02 і DEMO-10, replay Weekly Render і «Проєкт» |
| W15.4 | `session_01RSwaMQq2vvyUsSTJv7X6hX` | `node/W15.4-sql-package` | закрито (заархівовано 03.12.2026; PR #184 закрито без злиття; дизайн PR #187, #188; SQL-пакет M1–M6 у `main`, PR #193, не застосований) | 29.11–03.12.2026 | далі нова сесія: M1–M6 з репетицією, W15.8 валідатор |
| W15.4 | `session_01RSwaMQ2EMHKQVrvGsD83c7` | `node/W15.4-rehearsal` | в роботі (виконавець; репетиція M1–M6 у транзакції з відкатом, без живого запису; запущено штабом `session_01RSwaMU8AQLbETeE5jK9r3H` за «А» власника) | 03.12.2026 | очікується звіт і PR [W15.4]; живий запис — окреме «так» власника в сесії штабу |
| W6.2 | `session_01RSwaMT4xtCVGn2vYiG3ZEq` | `node/W6.2-json-contract` | в роботі (виконавець; лише крок 1 — документ JSON-контракту; без записів у базу й n8n; запущено штабом `session_01RSwaMU8AQLbETeE5jK9r3H`, «так» власника 04.12.2026) | 04.12.2026 | очікується PR [W6.2] і `docs/W6_2_JSON_CONTRACT.md`; кроки 2–4 — окремі «так» |
| W6.5 | `session_01RSwaMUVV4XCuZGpkttX2tN` | не відомий | в роботі (чекає відповіді власника: порядок блоків картки проєкту) | 27–28.11.2026 | Портфель погоджено (п. 53) |
| W2.4, W2.7 | `session_01RSwaMSbi3nXhwBQe25gTJw`, `session_01RSwaMTAHsQgWpsz6x1okwg` | `claude/phase3-line-conclusion` | закрито (PR #172 злито 27.11.2026) | 21–25.11.2026 | M5a/M5b/M6, парсер K6sm, K6sm через чернетку версії; `RELEASE_PLAN` §215–§219; не перевірено наживо: затвердження через n8n, шлях нагляду, Telegram |

Не відображено (потребує окремої звірки, `START_PROMPT_HQ` «Звірка з живим станом»):
- `session_01RSwaMPiLpJWCgLwo3rzBkb` (W2, «продовження після вкладки в Owner View»; питання власнику «Архівувати 11 сесій?»), `session_01RSwaMRKArRtN22nRCXt8cR` (відео), `session_01RSwaMThbnTPb5nenAdYGFa` (Фаза 3) — вузол карти не підтверджено.
- У `origin` 149 віддалених гілок (`git branch -r`, 29.11.2026); у реєстрі гілок виконавців немає. Розбір — окремий крок W0.2.
