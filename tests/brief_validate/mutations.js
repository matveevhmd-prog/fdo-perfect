// W15.8 (п. 55): мутаційний набір. 13 навмисно зіпсованих відповідей — по одній на критерій W15_4_BRIEF_ACCEPTANCE.md.
// Валідатор мусить спіймати кожну (код критерію в помилці = номер критерію). 0 пропущених; чиста база — 0 хибних відмов.
const fs = require('fs'), path = require('path');
const V = require('./validate.js'), R = require('./render.js');
const doc = JSON.parse(fs.readFileSync(path.join(__dirname, 'fixture_demo_2026-12-02.json'), 'utf8'));
const formulaIds = [...new Set(fs.readFileSync(path.join(__dirname, '../../docs/FORMULAS.md'), 'utf8').match(/\b[A-Z]{1,3}-\d{2}[a-z]?\b/g))];
const clone = o => JSON.parse(JSON.stringify(o));
const items = doc.sections[3].items, id1 = items[0].action.slot.id;
const good = {}; items.forEach(s => { good[s.action.slot.id] = s.action.template_text; });
const goodRes = V.validateSlots(doc, good), goodOut = R.renderBrief(doc, goodRes.slots);
const chatGood = 'Станом на 02.12.2026. Проєктів 10.\nDEMO-07 🔴 різниця −285 607 грн.\nDEMO-02 🟢 в межах плану.';
let n = 0, fail = 0;
function t(name, cond, info) { n++; if (!cond) { fail++; console.log('FAIL', name, info === undefined ? '' : JSON.stringify(info)); } else console.log('ok  ', name); }

// чиста база: 0 хибних відмов
t('база: документ без помилок (з перевіркою ref за FORMULAS)', V.validateDoc(doc, { formulaIds }).length === 0, V.validateDoc(doc, { formulaIds }));
t('база: слоти з шаблонів проходять', goodRes.ok, goodRes.errors);
t('база: рендер проходить validateRender', V.validateRender(doc, goodOut).length === 0, V.validateRender(doc, goodOut));
t('база: чат узгоджений з документом', V.validateChat(doc, chatGood).length === 0, V.validateChat(doc, chatGood));
t('база: nextStep → accept', V.nextStep(doc, good, 0).action === 'accept');

// мутація k → функція, що повертає масив помилок; очікуємо хоча б одну з code === k
const M = {
  1: () => { const d = clone(doc); d.sections.splice(1, 1); return V.validateDoc(d); },                                   // зникла секція Rework
  2: () => { const d = clone(doc); delete d.sections[1].zero; return V.validateDoc(d); },                                // Rework без «zero»
  3: () => { const d = clone(doc); const p = d.sections[2].items; [p[0], p[1]] = [p[1], p[0]]; return V.validateDoc(d); }, // порядок за різницею порушено
  4: () => { const d = clone(doc); d.sections[2].items[0].color = 'yellow'; return V.validateDoc(d); },                  // жовтий
  5: () => V.validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + ' Збиток 999 грн.' })).errors,            // число, якого немає в SQL
  6: () => { const d = clone(doc); d.sections[0].rows[0].ref = 'P-99'; return V.validateDoc(d, { formulaIds }); },       // ref без ID у FORMULAS
  7: () => { const d = clone(doc); d.sections[3].items[0].action.type = 'ask'; return V.validateDoc(d); },               // тип дії поза command/propose/call
  8: () => { const d = clone(doc); d.sections[3].items[0].action.to_role = 'Фіндиректор'; return V.validateDoc(d); },   // дія Фіндиректору
  9: () => { const o = clone(goodOut); o.head_visible_lines = 14; return V.validateRender(doc, o); },                  // шапка 14 > 12
  10: () => { const d = clone(doc); d.meta.last_report = '2026-11-30'; return V.validateDoc(d); },                      // дата звіту ПМа в шапці (п. 59)
  11: () => { const d = clone(doc); d.counts.groups.in_plan += 1; d.counts.groups.deviation -= 1; return V.validateDoc(d); }, // сума збігається, склад — ні
  12: () => V.validateChat(doc, 'DEMO-08 🔴 без критичних сигналів.\nDEMO-02 🟢.'),                                       // чат розходиться з брифінгом
  13: () => V.validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + ' Ефективність_гроші_ПМ найгірша в портфелі.' })).errors // нова назва і порівняння
};
for (let k = 1; k <= 13; k++) { const e = M[k](); t('мутація ' + k + ' піймана (код ' + k + ')', e.some(x => x.code === k), e); }

// додаткові мутації (вторинні шляхи критеріїв)
let e = V.validateDoc(doc, { formulaIds: formulaIds.filter(x => x !== 'S-11') }); t('6 ref S-11 прибрано з довідника → помилка', e.some(x => x.code === 6));
e = V.validateDoc((() => { const d = clone(doc); d.sections[2].items[1].profit_diff = -999999; return d; })()); t('3 різниця прибутку не за зростанням', e.some(x => x.code === 3));
e = V.validateDoc((() => { const d = clone(doc); d.sections[2].items[9].group = 'in_plan'; return d; })()); t('3/11 група no_forecast у середині переліку', e.some(x => x.code === 3 || x.code === 11));
e = V.validateDoc((() => { const d = clone(doc); delete d.sections[3].items[0].action.proposal; return d; })()); t('8 немає позначки proposal', e.some(x => x.code === 8));
let o = clone(goodOut); o.messages = o.messages.map(x => x.split('адресат запропоновано системою').join('адресат')); t('8 рендер без «адресат запропоновано системою»', V.validateRender(doc, o).some(x => x.code === 8));
o = clone(goodOut); o.messages[0] += 'x'.repeat(4001); t('9 повідомлення > 4000', V.validateRender(doc, o).some(x => x.code === 9));
o = clone(goodOut); o.messages[0] = o.messages[0].replace('</pre>', ''); t('9 незбалансований тег', V.validateRender(doc, o).some(x => x.code === 9));
o = clone(goodOut); o.messages[0] = o.messages[0].replace('Дані оновлено', 'Оновлено'); t('10 немає «Дані оновлено»', V.validateRender(doc, o).some(x => x.code === 10));
o = clone(goodOut); o.messages[0] += '\nЗвіти ПМів: 3 з 10'; t('10 блок «Звіти ПМів» (п. 59)', V.validateRender(doc, o).some(x => x.code === 10));
o = clone(goodOut); o.messages[0] = o.messages[0].replace('DEMO-02 ·', 'DEMO-XX ·'); t('3 проєкт зник із рендера', V.validateRender(doc, o).some(x => x.code === 3));
o = clone(goodOut); o.fallback_items = 1; t('9 запасний текст без позначки', V.validateRender(doc, o).some(x => x.code === 9));
e = V.validateChat(doc, 'Проєктів 7.'); t('12 лічильник проєктів у чаті', e.some(x => x.code === 12));
e = V.validateChat(doc, 'DEMO-07: збиток 111 111 грн.'); t('12 чуже число в чаті', e.some(x => x.code === 12));
const withText = x => V.validateSlots(doc, Object.assign({}, good, { [id1]: good[id1] + x })).errors.length > 0;
t('4 емодзі в тексті дії', withText(' 🟢'));
t('13 markdown у тексті дії', withText(' **важливо**'));
t('13 найбільший у тексті', withText(' Найбільший ризик.'));
t('п. 49 «втрачені» у тексті', withText(' Втрачені гроші.'));
t('п. 14 EVM-термін SPI', withText(' SPI нижче плану.'));

// повтор, запасний шаблон, сповіщення оператору
const bad = Object.assign({}, good, { [id1]: good[id1] + ' 999 грн' });
let s1 = V.nextStep(doc, bad, 0);
t('R1 перша помилка → repair з переліком', s1.action === 'repair' && /story-1: число 999/.test(s1.prompt) && s1.attempts === 1, s1);
let s2 = V.nextStep(doc, bad, 1);
t('R2 друга помилка → repair', s2.action === 'repair' && s2.attempts === 2);
let s3 = V.nextStep(doc, bad, 2);
t('R3 після 2 повторів → fallback + сповіщення оператору', s3.action === 'fallback' && s3.slots[id1].fallback === true && s3.slots[id1].text === items[0].action.template_text && /не пройшла перевірку якості після 3 спроб/.test(s3.alert) && s3.alert.includes('DEMO-07'), s3);
t('R4 ліміт повторів керується opts.maxRepairs', V.nextStep(doc, bad, 0, { maxRepairs: 0 }).action === 'fallback');
t('R5 нерозібрана відповідь моделі (null) → усі слоти fallback', V.nextStep(doc, null, 2).slots['story-1'].fallback && V.nextStep(doc, null, 2).errors.length === items.length);
const fb = R.renderBrief(doc, s3.slots);
t('R6 запасний текст у рендері з позначкою; validateRender чистий', fb.messages.join('').includes('не пройшов перевірку якості') && V.validateRender(doc, fb).length === 0, V.validateRender(doc, fb));
t('R7 текст повтору не містить чисел чи назв із помилки поза переліком', !/DEMO-0[1-6]/.test(s1.prompt));

console.log(n - fail + '/' + n + ' passed'); process.exit(fail ? 1 : 0);
