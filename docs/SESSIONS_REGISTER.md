# ARCHI — реєстр сесій (штаб)
Версія 1 · 29.11.2026 · веде штаб (`docs/START_PROMPT_HQ.md` v4.1). Мова реєстру — **індекси WBS** з `docs/ROADMAP_TO_RELEASE.md` (W-N.N): вузла, якого немає на карті, у реєстрі бути не може (перевіряє `scripts/check_docs.py`). Вузол зі статусом «в роботі» одночасно записаний лише в одному рядку.

Статуси: `в роботі` · `на перевірці` · `закрито`. Імена: гілка `node/<ID>-<slug>`, назва сесії `[<ID>] …`, тег `node:<ID>`, префікс коміту й PR `[<ID>]`. Записи нижче до 29.11.2026 — відновлені за `git log` і `RELEASE_PLAN`: імена гілок і ID сесії поза цим стандартом.

| Вузол | Сесія | Гілка | Статус | Дата | Результат |
|---|---|---|---|---|---|
| W0.3, W15.4 | `session_01RSwaMTHcewiLaNjBdHbRnQ` | `claude/cto-checkpoint-27-11-2026` | на перевірці (PR #173, merge — за «так») | 27–29.11.2026 | `CTO_CHECKPOINT_27.11.2026.md`, `…28.11.2026.md`, промпт checkpoint v2.0; `RELEASE_PLAN` §228; n8n Morning Brief `7be5da7d`; `START_PROMPT_HQ` v4.1 |
| W15.4, W6.5 | не відомий | `claude/phase3-line-conclusion` | закрито (PR #174 злито) | 28.11.2026 | `RELEASE_PLAN` §226, §227; n8n Morning Brief `c6737c47`; `CLAUDE.md` п. 53 |
