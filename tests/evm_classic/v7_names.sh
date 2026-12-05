#!/usr/bin/env bash
# V7: чистота назв (CLAUDE.md п. 14). Запуск з кореня репозиторію. Критерій: обидва блоки порожні.
set -u
echo '--- Archi-назви/входи у файлах гілки EVM (має бути порожньо):'
grep -n -i -E 'готовність пма|ефективність виконання|archi_thresholds|pct_complete|earned_value_contract|готовність_pct' \
  sql/2026-11-01_evm_classic_f1b_functions.sql sql/2026-11-01_evm_classic_f1_tables.sql sql/2026-12-05_w7_4_miniapp_evm.sql 2>/dev/null
echo '--- Класичні назви як підписи в Archi-коді Mini App/SQL (має бути порожньо):'
grep -n -E "'(CPI|SPI|EV|PV|TCPI|EAC|VAC|BAC)'|\"(CPI|SPI|EV|PV|TCPI|EAC|VAC|BAC)\"" sql/2026-12-04_w6_2_miniapp_functions.sql miniapp/js/*.js 2>/dev/null
