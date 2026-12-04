// W15.8 (п. 55 CLAUDE.md): код-валідатор брифінгу, шар 1. Перевіряє документ `archi_brief_doc` і слоти моделі.
// Це еталон: той самий код ставиться у вузол n8n «Validate Slots» між маркерами <validate> (M3).
// Критерії — docs/W15_4_BRIEF_ACCEPTANCE.md (номери в `code`). Модель не вигадує: числа, адресат, тип дії, колір — лише з SQL.
// <validate>
function briefNumbers(txt) {
  // дзеркало SQL archi_brief_numbers: числа з пробілами розрядів і комою, нормалізовані («1 234,5» -> «1234.5»)
  var out = {}, m, re = /(\d+(?: \d{3})*(?:[.,]\d+)*)/g;
  while ((m = re.exec(String(txt || ''))) !== null) out[m[1].replace(/ /g, '').replace(/,/g, '.')] = 1;
  return Object.keys(out);
}
var BRIEF_FORBIDDEN = [
  { re: /фіндиректор/i, why: 'дія Фіндиректору заборонена (п. 54)' },
  { re: /🟡/, why: 'жовтого немає (п. 15)' },
  { re: /залишок/i, why: 'термін «залишок» прибрано, лише ETC (п. 1)' },
  { re: /\b(cpi|spi|bac|eac|tcpi|vac)\b/i, why: 'терміни класичного EVM не в гілці Archi (п. 14)' },
  { re: /ефективність_гроші|ефективність \(гроші\)_пмa?/i, why: 'вигадана назва (п. 14, правило 16)' },
  { re: /втрачен[іа]|затриман[іа]|під загрозою/i, why: 'сутності, прибрані власником (п. 49)' },
  { re: /найбільший касовий ризик/i, why: 'порівняння/висновок про касу вигадане (п. 49: лише коментар з SQL)' }
];
var BRIEF_TYPES = { command: 1, propose: 1, call: 1 };
function validateDoc(doc) {
  var e = [], tot = doc.meta && doc.meta.projects_total, ids = [];
  function bad(code, msg) { e.push({ code: code, msg: msg }); }
  var order = (doc.sections || []).map(function (s) { return s.id; }).join(',');
  if (order !== 'portfolio,rework,projects,actions') bad(1, 'порядок секцій: ' + order);
  var rw = (doc.sections || []).filter(function (s) { return s.id === 'rework'; })[0];
  if (!rw || typeof rw.zero !== 'boolean') bad(2, 'секція rework відсутня або без zero');
  var g = (doc.counts && doc.counts.groups) || {}, st = (doc.counts && doc.counts.status) || {};
  if ((g.deviation || 0) + (g.in_plan || 0) + (g.no_forecast || 0) !== tot) bad(11, 'сума груп ≠ проєктів');
  if ((st.red || 0) + (st.green || 0) !== tot) bad(11, 'сума статусів ≠ проєктів');
  if (/🟡/.test(JSON.stringify(doc))) bad(4, 'жовтий емодзі в документі');
  (function walk(o) {
    if (o && typeof o === 'object') Object.keys(o).forEach(function (k) {
      if ((k === 'color' || k === 'color_plan' || k === 'color_target') && o[k] !== 'red' && o[k] !== 'green') bad(4, 'колір ' + o[k]);
      walk(o[k]);
    });
  })(doc);
  var pr = (doc.sections || []).filter(function (s) { return s.id === 'projects'; })[0];
  if (!pr || pr.items.length !== tot) bad(3, 'у переліку проєктів не всі');
  var ac = (doc.sections || []).filter(function (s) { return s.id === 'actions'; })[0];
  var items = ac ? ac.items : [];
  if (items.length > 5) bad(9, 'історій більше 5');
  items.forEach(function (s) {
    ids.push(s.project_id);
    var a = s.action || {};
    if (!BRIEF_TYPES[a.type]) bad(7, s.project_id + ': тип дії ' + a.type);
    if (!a.template_text) bad(7, s.project_id + ': немає шаблонного тексту');
    if (/фіндиректор/i.test(a.to_role || '')) bad(8, s.project_id + ': адресат Фіндиректор');
    if (!a.to_role) bad(8, s.project_id + ': немає адресата');
    if (!(s.insight && s.insight.length) && !(s.impact && s.impact.length)) bad(7, s.project_id + ': немає Insight/Impact');
    if (!a.slot || !a.slot.id) bad(10, s.project_id + ': немає слота');
  });
  if (ids.length !== new Set(ids).size) bad(9, 'дубль проєкту в історіях');
  var tl = ac && ac.tail;
  if (!tl || !Array.isArray(tl.waiting) || !Array.isArray(tl.other)) bad(1, 'actions.tail відсутній (Н-2)');
  else ['waiting', 'other'].forEach(function (k) { tl[k].forEach(function (w) { if (ids.indexOf(w.project_id) >= 0) bad(9, 'tail.' + k + ' повторює історію ' + w.project_id); }); });
  (doc.group_actions || []).forEach(function (ga) {
    if (ga.kind === 'acts_group') (ga.items || []).forEach(function (i) { if (ids.indexOf(i.project_id) >= 0) bad(9, 'група актів повторює історію ' + i.project_id); });
  });
  return e;
}
// slots: { 'story-1': 'текст моделі', ... }. Повертає { ok, errors, slots } — slots з заміною на шаблон і міткою для зламаних.
function validateSlots(doc, slots, opts) {
  var e = [], out = {}, mark = (opts && opts.fallbackMark) || '⚠️ не пройшов перевірку якості';
  var items = ((doc.sections || []).filter(function (s) { return s.id === 'actions'; })[0] || { items: [] }).items;
  var known = {};
  items.forEach(function (s) {
    var sl = s.action.slot, id = sl.id; known[id] = 1;
    var txt = slots && slots[id], errs = [];
    if (typeof txt !== 'string' || !txt.trim()) errs.push('слот порожній');
    else {
      if (txt.length > sl.max_len) errs.push('довжина ' + txt.length + ' > ' + sl.max_len);
      var allowed = {}; (sl.allowed_numbers || []).forEach(function (n) { allowed[n] = 1; });
      briefNumbers(txt.split(s.project_id).join('')).forEach(function (n) { if (!allowed[n]) errs.push('число ' + n + ' немає в SQL'); });
      BRIEF_FORBIDDEN.forEach(function (f) { if (f.re.test(txt)) errs.push(f.why); });
      if (/https?:\/\//i.test(txt)) errs.push('посилання у тексті дії');
    }
    if (errs.length) { errs.forEach(function (m) { e.push({ code: 5, slot: id, msg: m }); }); out[id] = { text: s.action.template_text, fallback: true, mark: mark }; }
    else out[id] = { text: txt.trim(), fallback: false };
  });
  Object.keys(slots || {}).forEach(function (k) { if (!known[k]) e.push({ code: 13, slot: k, msg: 'слот не з документа' }); });
  return { ok: e.length === 0, errors: e, slots: out };
}
// </validate>
if (typeof module !== 'undefined') module.exports = { validateDoc: validateDoc, validateSlots: validateSlots, briefNumbers: briefNumbers };
