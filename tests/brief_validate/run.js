const fs = require('fs'), path = require('path');
const { validateDoc, validateSlots, briefNumbers } = require('./validate.js');
let fail = 0, n = 0;
function t(name, cond, info) { n++; if (!cond) { fail++; console.log('FAIL', name, info === undefined ? '' : JSON.stringify(info)); } else console.log('ok  ', name); }
const doc = JSON.parse(fs.readFileSync(path.join(__dirname, 'fixture_demo_2026-12-02.json'), 'utf8'));
const clone = o => JSON.parse(JSON.stringify(o));
const items = doc.sections.find(s => s.id === 'actions').items;
const good = {}; items.forEach(s => { good[s.action.slot.id] = s.action.template_text; });

// документ
t('1 документ DEMO чистий', validateDoc(doc).length === 0, validateDoc(doc));
let d = clone(doc); d.sections.reverse(); t('1 порядок секцій', validateDoc(d).some(x => x.code === 1));
d = clone(doc); d.counts.groups.in_plan += 1; t('11 сума груп', validateDoc(d).some(x => x.code === 11));
d = clone(doc); d.sections[0].rows[0].color = 'yellow'; t('4 колір yellow', validateDoc(d).some(x => x.code === 4));
d = clone(doc); d.sections[3].items[0].action.to_role = 'Фіндиректор'; t('8 Фіндиректор', validateDoc(d).some(x => x.code === 8));
d = clone(doc); d.sections[3].items[1].project_id = d.sections[3].items[0].project_id; t('9 дубль проєкту', validateDoc(d).some(x => x.code === 9));
d = clone(doc); d.sections[3].items[0].action.type = 'ask'; t('7 тип дії', validateDoc(d).some(x => x.code === 7));
d = clone(doc); d.sections[2].items.pop(); t('3 не всі проєкти', validateDoc(d).some(x => x.code === 3));
d = clone(doc); d.sections[1].zero = 'так'; t('2 rework zero', validateDoc(d).some(x => x.code === 2));

d = clone(doc); delete d.sections[3].tail; t('1 tail відсутній', validateDoc(d).some(x => x.code === 1));
d = clone(doc); d.sections[3].tail.waiting.push({ project_id: d.sections[3].items[0].project_id }); t('9 tail повторює історію', validateDoc(d).some(x => x.code === 9));
// слоти
let r = validateSlots(doc, good); t('5 шаблонні тексти проходять', r.ok && Object.values(r.slots).every(s => !s.fallback), r.errors);
const id1 = items[0].action.slot.id, pid1 = items[0].project_id;
r = validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + ' Це коштувало 999 грн.' })); t('5 чуже число → шаблон', !r.ok && r.slots[id1].fallback && r.slots[id1].text === items[0].action.template_text, r.errors);
r = validateSlots(doc, Object.assign({}, good, { [id1]: good[id1].replace('Підготуйте', 'Фіндиректору підготувати') })); t('8 Фіндиректор у тексті', r.slots[id1].fallback);
r = validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + ' CPI проєкту 0,9.' })); t('13 термін EVM', r.slots[id1].fallback);
r = validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + ' Найбільший касовий ризик у портфелі.' })); t('13 вигадане порівняння', r.slots[id1].fallback);
r = validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + ' 🟡' })); t('4 жовтий у тексті', r.slots[id1].fallback);
r = validateSlots(doc, Object.assign({}, good, { [id1]: 'x'.repeat(items[0].action.slot.max_len + 1) })); t('9 довжина > max_len', r.slots[id1].fallback);
r = validateSlots(doc, Object.assign({}, good, { [id1]: '' })); t('5 порожній слот', r.slots[id1].fallback);
r = validateSlots(doc, Object.assign({}, good, { 'story-99': 'a' })); t('13 слот не з документа', r.errors.some(x => x.slot === 'story-99'));
r = validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + ' https://x.y' })); t('посилання', r.slots[id1].fallback);
// ID проєкту (DEMO-07) не вважається числом; числа з пробілами розрядів нормалізуються
t('нормалізація чисел', JSON.stringify(briefNumbers('грн 3 049 200 і 0,67; DEMO-07 1,00').sort()) === JSON.stringify(['0.67', '07', '1.00', '3049200']));
console.log(n - fail + '/' + n + ' passed'); process.exit(fail ? 1 : 0);
