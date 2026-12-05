#!/usr/bin/env bash
# V7: чистота назв (CLAUDE.md п. 14). Запуск з кореня репозиторію. Критерій: усі блоки порожні (окрім пояснених у README).
set -u
echo '--- 1. Archi-назви/входи у файлах гілки EVM (має бути порожньо):'
grep -n -i -E 'готовність пма|ефективність виконання|archi_thresholds|pct_complete|earned_value_contract|готовність_pct' \
  sql/2026-11-01_evm_classic_f1b_functions.sql sql/2026-11-01_evm_classic_f1_tables.sql sql/2026-12-05_w7_4_miniapp_evm.sql 2>/dev/null
echo '--- 2. Класичні назви як підписи в Archi-коді Mini App/SQL (має бути порожньо):'
grep -n -E "'(CPI|SPI|EV|PV|TCPI|EAC|VAC|BAC)'|\"(CPI|SPI|EV|PV|TCPI|EAC|VAC|BAC)\"" sql/2026-12-04_w6_2_miniapp_functions.sql miniapp/js/*.js 2>/dev/null
echo '--- 3. Вузли n8n (workflows/DEMO_Archi_Agent_Core.json): згадки CPI/SPI/TCPI/EAC/VAC поза іменами змінних CPI_*:'
python3 - <<'PY'
import json, re
w = json.load(open('workflows/DEMO_Archi_Agent_Core.json'))
pat = re.compile(r'(?<![A-Za-z_])(CPI|SPI|TCPI|EAC|VAC)(?![A-Za-z_])')
for n in w['nodes']:
    t = json.dumps(n.get('parameters', {}), ensure_ascii=False)
    for m in pat.finditer(t):
        print(n['name'], '…' + t[max(0, m.start()-60):m.end()+40].replace('\\n', ' ') + '…')
PY
