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
| W15.4 | `session_01RSwaMQ2EMHKQVrvGsD83c7` | `node/W15.4-rehearsal` | закрито (заархівовано; PR #201, #211 злито; живий запис M1, M1в виконано штабом за «так» 04.12.2026) | 03.12.2026 | очікується звіт і PR [W15.4]; живий запис — окреме «так» власника в сесії штабу |
| W6.2 | `session_01RSwaMT4xtCVGn2vYiG3ZEq` | `node/W6.2-json-contract` | закрито (PR #209 злито 04.12.2026; виконавець Штаб-2 · Вик-2.1; лише крок 1 — документ JSON-контракту) | 04.12.2026 | очікується PR [W6.2] і документ JSON-контракту (ім’я файлу — після створення); кроки 2–4 — окремі «так» |
| W6.5 | `session_01RSwaMUVV4XCuZGpkttX2tN` | не відомий | в роботі (чекає відповіді власника: порядок блоків картки проєкту) | 27–28.11.2026 | Портфель погоджено (п. 53) |
| W2.4, W2.7 | `session_01RSwaMSbi3nXhwBQe25gTJw`, `session_01RSwaMTAHsQgWpsz6x1okwg` | `claude/phase3-line-conclusion` | закрито (PR #172 злито 27.11.2026) | 21–25.11.2026 | M5a/M5b/M6, парсер K6sm, K6sm через чернетку версії; `RELEASE_PLAN` §215–§219; не перевірено наживо: затвердження через n8n, шлях нагляду, Telegram |
| W6.2 | `session_01RSwaMSgWHKZiKpn5bmk2oF`, `session_01RSwaMT1kQo1zbGuzSieCw9` | `node/W6.2-sql-functions`, `node/W6.2-frontend` | в роботі (Штаб-3 · Вик-3.1 крок 2 SQL; Вик-3.2 крок 4 фронтенд; без живих записів до «так» власника) | 04.12.2026 | очікуються PR [W6.2] і звіти |
| W7.4, W6.4 | `session_01RSwaMS2azbhgNCt64yFtEJ` | `node/W7.4-evm-verify` | закрито (Штаб-3 · Вик-3.5: V1–V5, V7 пройдено; `miniapp_evm` застосовано; демо-факти «видано» DEMO-01…10; V6, V8, V9 відкриті) | 05.12.2026 | PR [W7.4] |
| W15.4 | `session_01RSwaMU9ZkEGdd48Uh7cjnA` | `node/W15.4-m3-n8n` | закрито (Штаб-3 · Вик-3.3 M3: PR #214 і #217 злито 05.12.2026; міграції `no_report_dates`, `profit_diff`, `ordinals` застосовано; Morning Brief опубліковано) | 04–05.12.2026 | `RELEASE_PLAN` §250, §260, §261; далі: M4 (чат Q1) |
| W15.8 | `session_01RSwaMU96TpXYxWwwgmEb9y` | `node/W15.8-validator-layer1` | закрито (PR #227 злито 05.12.2026; код у n8n опубліковано, PR #229 — журнал) | 05.12.2026 | далі: M4 (validateChat), критерії 6 і 7 в n8n, синхронізація з W15.4-m3-n8n |
| W15.9 | `session_01RSwaMTkySbSkTHqqWZ4mQm` | не відомий | в роботі (Штаб-3 · Вик-3.7: вимір якості на золотому наборі, пороги [X],[Y],[Z]; офлайн) | 05.12.2026 | очікуються PR [W15.9] і звіт |
| W6.2 | `session_01RSwaMTzDR7bwkimF62uUuK` | `node/W6.2-gateway-contract` | закрито (Штаб-3 · Вик-3.4 крок 3: шлюз уже створила паралельна сесія, PR #219 злито 04.12.2026; тут виправлено `initData`, PR #221) | 04.12.2026 | живе приймання з Telegram і крок 5 (Cloudflare Pages) — за окремим «так» власника |
| W15.4 | `session_01RSwaMQMaC6pPzA84AoMUdy` | `node/W15.4-m4` | в роботі (Штаб-3 · Вик-3.8 M4; до «так» власника в його сесії лише офлайн) | 05.12.2026 | очікуються PR [W15.4] і звіт |
| W6.4 | `session_01RSwaMScwDZycVLASYct8Qf` | `node/W6.4-evm-tab` | в роботі (Штаб-3 · Вик-3.10: сторінки evm і evm_portfolio у шлюзі й фронтенді; живі зміни лише за «так» власника) | 06.12.2026 | очікуються PR [W6.4] і звіт |

Не відображено (потребує окремої звірки, `START_PROMPT_HQ` «Звірка з живим станом»):
- `session_01RSwaMPiLpJWCgLwo3rzBkb` (W2, «продовження після вкладки в Owner View»; питання власнику «Архівувати 11 сесій?»), `session_01RSwaMRKArRtN22nRCXt8cR` (відео), `session_01RSwaMThbnTPb5nenAdYGFa` (Фаза 3) — вузол карти не підтверджено.
- У `origin` 149 віддалених гілок (`git branch -r`, 29.11.2026); у реєстрі гілок виконавців немає. Розбір — окремий крок W0.2.

## Нумерація сесій (власник, 04.12.2026; `CLAUDE.md` правило 21)
Зразок назви: штаб — `Штаб-N · [вузол] тема`; виконавець — `Штаб-N · Вик-N.K · [вузол] тема`. Попередник штабу — Штаб-(N−1), наступник — Штаб-(N+1); паралельні виконавці одного штабу мають однакове N і різні K. Інших назв не вводити.

| Номер | Сесія | Родич (хто запустив) | Статус |
|---|---|---|---|
| Штаб-1 | `session_01RSwaMTQtDE1qbdt57n3cQ9` | — | закрито (29.11–03.12.2026) |
| Штаб-1 · Вик-1.1 | `session_01RSwaMQq2vvyUsSTJv7X6hX` (W15.4 ревізія) | Штаб-1 | закрито |
| Штаб-1 · Вик-1.2 | `session_01RSwaMQ8mWFixySpsHTsKWn` (WD.13) | Штаб-1 | закрито |
| Штаб-2 | `session_01RSwaMU8AQLbETeE5jK9r3H` | Штаб-1 | закрито (передача `HANDOVER_HQ_2026-12-04.md`) |
| Штаб-2 · Вик-2.1 | `session_01RSwaMT4xtCVGn2vYiG3ZEq` (W6.2 крок 1) | Штаб-2 | закрито |
| Штаб-2 · Вик-2.2 | `session_01RSwaMQ2EMHKQVrvGsD83c7` (W15.4 репетиція) | Штаб-2 | закрито |
| Штаб-3 | `session_01RSwaMU8dw3N78yVLETyQBr` | Штаб-2 | в роботі (план — `SESSION_PLAN_HQ3_2026-12-04.md`) |
| Штаб-3 · Вик-3.1 | `session_01RSwaMSgWHKZiKpn5bmk2oF` (W6.2 крок 2 SQL) | Штаб-3 | в роботі |
| Штаб-3 · Вик-3.2 | `session_01RSwaMT1kQo1zbGuzSieCw9` (W6.2 крок 4 фронтенд) | Штаб-3 | в роботі |
| Штаб-3 · Вик-3.3 | `session_01RSwaMU9ZkEGdd48Uh7cjnA` (W15.4 M3) | Штаб-3 | в роботі |
| Штаб-3 · Вик-3.4 | `session_01RSwaMTzDR7bwkimF62uUuK` (W6.2 крок 3 шлюз) | Штаб-3 | закрито |
| Штаб-3 · Вик-3.5 | `session_01RSwaMS2azbhgNCt64yFtEJ` (W7.4, W6.4 EVM) | Штаб-3 | закрито |
| Штаб-3 · Вик-3.6 | `session_01RSwaMU96TpXYxWwwgmEb9y` (W15.8) | Штаб-3 · Вик-3.4 | закрито |
| Штаб-3 · Вик-3.7 | `session_01RSwaMTkySbSkTHqqWZ4mQm` (W15.9) | Штаб-3 · Вик-3.4 | в роботі |
| Штаб-3 · Вик-3.8 | `session_01RSwaMQMaC6pPzA84AoMUdy` (W15.4 M4: чат Q1 читає `archi_brief_doc`) | Штаб-3 (прохання Вик-3.3, 05.12.2026) | в роботі |
| Штаб-3 · Вик-3.10 | `session_01RSwaMScwDZycVLASYct8Qf` (W6.4 EVM: шлюз і фронтенд) | Штаб-3 (передача Вик-3.5, 06.12.2026) | в роботі |

Сесії `session_01RSwaMQbSN83se7TtMgySaq` («Креслення квартири») і `session_01RSwaMRKArRtN22nRCXt8cR` («Відео») — не штаб ARCHI, номерів не мають.
