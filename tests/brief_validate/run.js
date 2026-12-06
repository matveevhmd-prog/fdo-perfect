const fs = require('fs'), path = require('path');
const { validateDoc, validateSlots, briefNumbers } = require('./validate.js');
const R = require('./render.js');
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

// рендер (M3)
const res0 = validateSlots(doc, good); const out0 = R.renderBrief(doc, res0.slots);
t('R1 шапка = 12 видимих рядків (X, критерій 9)', out0.head_visible_lines === 12 && out0.head_visible_lines <= doc.meta.visible_lines_max, out0.head_visible_lines);
t('R2 кожне повідомлення ≤ 4000', out0.messages.every(m => m.length <= 4000), out0.messages.map(m => m.length));
const tagsOk = h => ['b', 'i', 'pre', 'blockquote'].every(g => (h.match(new RegExp('<' + g + '[ >]', 'g')) || []).length === (h.match(new RegExp('</' + g + '>', 'g')) || []).length);
t('R3 теги HTML збалансовані в кожному повідомленні', out0.messages.every(tagsOk));
const all0 = out0.messages.join('\n');
t('R4 немає 🟡 і «залишок»', !/🟡|залишок/i.test(all0));
t('R5 усі 10 проєктів у «Усі проєкти»', doc.sections[2].items.every(i => all0.includes(i.project_id + ' ·')));
t('R6 5 історій + 0 повторів проєкту заголовків', items.every((s, k) => all0.includes('<b>' + (k + 1) + '. ' + s.project_id + ':')));
t('R7 tail «Чекає вашого рішення» з DEMO-09', /Чекає вашого рішення[\s\S]*DEMO-09/.test(all0));
t('R8 Rework завжди: рядок «Стадій у переробці»', /Стадій у переробці: 1/.test(all0));
d = clone(doc); d.sections[1].zero = true; d.sections[1].items = []; t('R9 Rework без переробок — нулі', /Стадій у переробці: 0/.test(R.renderBrief(d, res0.slots).messages[0]));
const bad1 = validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + ' 999 грн' })); const outB = R.renderBrief(doc, bad1.slots);
t('R10 зламаний слот → шаблон + мітка', outB.fallback_items === 1 && outB.messages.join('').includes('не пройшов перевірку якості'));
const body = R.buildLlmRequest(doc); const bj = JSON.parse(body);
t('R11 запит до моделі: слот на кожну історію, без документа', JSON.parse(bj.messages[0].content).items.length === items.length && !/sections|group_actions/.test(bj.messages[0].content));
t('R12 розбір відповіді моделі', JSON.stringify(R.parseLlmSlots([{ type: 'text', text: '```json\n{"items":[{"id":"story-1","message":"x"}]}```' }])) === '{"story-1":"x"}' && R.parseLlmSlots([{ type: 'text', text: 'не json' }]) === null);
t('R13 запит на виправлення містить помилки', JSON.parse(R.buildRepairRequest(body, 'old', [{ slot: 'story-1', msg: 'число 999' }])).messages.length === 3);
t('R14 п. 59: немає «Звіти ПМів» і дати звіту ПМа', !/Звіти ПМів|Останній звіт|Звітів немає/.test(all0) && /Дані оновлено/.test(all0));
// R15: у пісочниці n8n масиви документа з іншого контексту (vm): instanceof Array хибний, Array.isArray вірний (виявлено в чаті Q1 05.12.2026)
{ const vm = require('vm'); const foreign = vm.runInNewContext('(' + JSON.stringify(doc) + ')'); t('R15 документ з чужого контексту проходить validateDoc', validateDoc(foreign).length === 0, validateDoc(foreign)); }
console.log(n - fail + '/' + n + ' passed'); process.exit(fail ? 1 : 0);
