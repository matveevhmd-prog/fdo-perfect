// W15.4 / M4: Q1 у чаті = archi_brief_doc (критерій 12), перевірка по ВСІХ проєктах документа.
// Вхід: JSON з живого SQL {doc:{…}} (файл — аргумент 1). Рендер і валідатори — ті самі, що в n8n (tests/brief_validate).
const fs = require('fs'), path = require('path');
const R = require('../../tests/brief_validate/render.js'), V = require('../../tests/brief_validate/validate.js');
const raw = JSON.parse(fs.readFileSync(process.argv[2], 'utf8')); const doc = raw.doc || raw;
const slots = {}; doc.sections[3].items.forEach(s => { slots[s.action.slot.id] = { text: s.action.template_text, fallback: false }; });
const out = R.renderBrief(doc, slots), all = out.messages.join('\n');
let bad = 0; const chk = (c, m) => { if (!c) { bad++; console.log('FAIL', m); } };
doc.sections[2].items.forEach(p => {
  const line = all.split('\n').find(l => l.indexOf(p.project_id + ' ·') >= 0 && /^(🟢|🔴)/.test(l) && /різниця|в межах плану|без прогнозу/.test(l));
  chk(!!line, p.project_id + ': рядка в «Усі проєкти» немає');
  if (!line) return;
  const want = p.group === 'no_forecast' ? '🔴' : (p.group === 'in_plan' ? '🟢' : (p.color === 'green' ? '🟢' : '🔴'));
  chk(line.startsWith(want), p.project_id + ': колір ' + line[0] + ' ≠ документ ' + want);
  if (p.group === 'in_plan') chk(/в межах плану/.test(line), p.project_id + ': не «в межах плану»');
  if (p.group === 'deviation') chk(line.indexOf((p.profit_diff < 0 ? '−' : '+') + String(Math.abs(Math.round(p.profit_diff))).replace(/\B(?=(\d{3})+(?!\d))/g, ' ')) >= 0, p.project_id + ': різниця прибутку');
});
const g = doc.counts.groups, st = doc.counts.status;
chk(g.deviation + g.in_plan + g.no_forecast === doc.meta.projects_total && st.red + st.green === doc.meta.projects_total, 'сума груп/статусів ≠ проєктів');
doc.sections[3].items.forEach(s => chk(all.indexOf(s.action.template_text.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')) >= 0, s.project_id + ': текст дії не з SQL'));
const errs = V.validateDoc(doc).concat(V.validateRender(doc, out)); errs.forEach(e => chk(false, 'валідатор ' + e.code + ': ' + e.msg));
console.log('проєктів у документі:', doc.sections[2].items.length, '| історій:', doc.sections[3].items.length, '| повідомлень:', out.messages.length, '| розбіжностей:', bad);
process.exit(bad ? 1 : 0);
