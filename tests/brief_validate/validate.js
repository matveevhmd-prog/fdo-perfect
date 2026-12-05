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
  { code: 8, re: /фіндиректор/i, why: 'дія Фіндиректору заборонена (п. 54)' },
  { code: 4, re: /🟡/, why: 'жовтого немає (п. 15)' },
  { code: 13, re: /залишок/i, why: 'термін «залишок» прибрано, лише ETC (п. 1)' },
  { code: 13, re: /\b(cpi|spi|bac|eac|tcpi|vac)\b/i, why: 'терміни класичного EVM не в гілці Archi (п. 14)' },
  { code: 13, re: /ефективність_гроші|ефективність \(гроші\)_пмa?/i, why: 'вигадана назва (п. 14, правило 16)' },
  { code: 13, re: /втрачен[іа]|затриман[іа]|під загрозою/i, why: 'сутності, прибрані власником (п. 49)' },
  { code: 13, re: /найбільший касовий ризик/i, why: 'порівняння/висновок про касу вигадане (п. 49: лише коментар з SQL)' },
  { code: 13, re: /[A-Za-zА-Яа-яІіЇїЄє]+_[A-Za-zА-Яа-яІіЇїЄє]+/, why: 'назва показника з підкресленням — вигадана (п. 14, правило 16)' },
  { code: 13, re: /найбільш\S*|найгірш\S*|найкращ\S*|найменш\S*|найвищ\S*|найнижч\S*/i, why: 'порівняння між проєктами, якого немає в документі (критерій 13)' },
  { code: 13, re: /[<>*#`]|\bhtml\b/i, why: 'розмітка (markdown/HTML) у тексті дії' }
];
function hasEmoji(txt) {
  var t = String(txt || ''), i, c;
  for (i = 0; i < t.length; i++) { c = t.charCodeAt(i); if ((c >= 55356 && c <= 55358) || (c >= 9728 && c <= 10175) || c === 65039) return true; }
  return false;
}
var BRIEF_TYPES = { command: 1, propose: 1, call: 1 };
function validateDoc(doc, opts) {
  opts = opts || {};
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
  // критерій 3: порядок переліку — групи deviation → in_plan → no_forecast; у deviation різниця прибутку за зростанням; order_key наскрізний
  (function () {
    var rank = { deviation: 0, in_plan: 1, no_forecast: 2 }, prev = -1, prevK = 0, prevD = null, cnt = { deviation: 0, in_plan: 0, no_forecast: 0 }, ck = { red: 0, green: 0 };
    ((pr && pr.items) || []).forEach(function (p) {
      if (!(p.group in rank)) { bad(3, p.project_id + ': група ' + p.group); return; }
      cnt[p.group] += 1; if (p.color === 'red' || p.color === 'green') ck[p.color] += 1;
      if (rank[p.group] < prev) bad(3, p.project_id + ': порушено порядок груп');
      if (p.order_key <= prevK) bad(3, p.project_id + ': order_key не зростає');
      if (p.group === 'deviation' && prevD !== null && typeof p.profit_diff === 'number' && p.profit_diff < prevD) bad(3, p.project_id + ': різниця прибутку не за зростанням');
      if (p.group === 'deviation') prevD = typeof p.profit_diff === 'number' ? p.profit_diff : prevD;
      prev = rank[p.group]; prevK = p.order_key;
    });
    // критерій 11: лічильники = фактичний склад переліку (а не лише сума = N)
    if (pr && pr.items.length === tot) {
      ['deviation', 'in_plan', 'no_forecast'].forEach(function (k) { if ((g[k] || 0) !== cnt[k]) bad(11, 'counts.groups.' + k + ' = ' + (g[k] || 0) + ', у переліку ' + cnt[k]); });
      ['red', 'green'].forEach(function (k) { if ((st[k] || 0) !== ck[k]) bad(11, 'counts.status.' + k + ' = ' + (st[k] || 0) + ', у переліку ' + ck[k]); });
    }
  })();
  // критерій 6: кожен ref — з FORMULAS (opts.formulaIds) або пункт CLAUDE.md
  if (opts.formulaIds) {
    var okRef = {}; opts.formulaIds.forEach(function (x) { okRef[x] = 1; });
    (function walkRef(o) {
      if (o && typeof o === 'object') Object.keys(o).forEach(function (k) {
        if (k === 'ref' && typeof o[k] === 'string' && !okRef[o[k]] && !/^CLAUDE п\. \d+$/.test(o[k])) bad(6, 'ref без джерела: ' + o[k]);
        if (k === 'refs' && Array.isArray(o[k])) o[k].forEach(function (r) { if (!okRef[r] && !/^CLAUDE п\. \d+$/.test(r)) bad(6, 'ref без джерела: ' + r); });
        walkRef(o[k]);
      });
    })(doc);
  }
  // критерій 10 (п. 59): дати звіту ПМа й блок «Звіти ПМів» у шапці документа немає
  if (doc.meta && (doc.meta.last_report || doc.meta.last_report_date || doc.meta.reports)) bad(10, 'у meta дата звіту ПМа (п. 59)');
  if (!doc.meta || doc.meta.visible_lines_max !== 12) bad(9, 'visible_lines_max має бути 12 (X, 02.12.2026)');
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
    if (typeof a.proposal !== 'boolean') bad(8, s.project_id + ': немає позначки proposal (адресат за правилом чи пропозиція)');
    if (!a.slot || !a.slot.id) bad(10, s.project_id + ': немає слота');
    if (!a.slot || typeof a.slot.max_len !== 'number' || !(a.slot.allowed_numbers instanceof Array)) bad(5, s.project_id + ': слот без max_len/allowed_numbers');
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
    if (typeof txt !== 'string' || !txt.trim()) errs.push({ code: 5, msg: 'слот порожній' });
    else {
      if (txt.length > sl.max_len) errs.push({ code: 9, msg: 'довжина ' + txt.length + ' > ' + sl.max_len });
      var allowed = {}; (sl.allowed_numbers || []).forEach(function (n) { allowed[n] = 1; });
      briefNumbers(txt.split(s.project_id).join('')).forEach(function (n) { if (!allowed[n]) errs.push({ code: 5, msg: 'число ' + n + ' немає в SQL' }); });
      BRIEF_FORBIDDEN.forEach(function (f) { if (f.re.test(txt)) errs.push({ code: f.code, msg: f.why }); });
      if (/https?:\/\//i.test(txt)) errs.push({ code: 13, msg: 'посилання у тексті дії' });
      if (hasEmoji(txt)) errs.push({ code: 4, msg: 'емодзі/колір у тексті дії (колір рахує лише SQL, п. 15)' });
      if (s.action.type === 'call' && !/^— /m.test(txt) && !/^Уточнити:/.test(txt.trim())) errs.push({ code: 7, msg: 'тип call: тези мають починатися з «— »' });
      if (s.action.type !== 'call' && /^— /m.test(txt)) errs.push({ code: 7, msg: 'тези «— » лише для типу call' });
    }
    if (errs.length) { errs.forEach(function (m) { e.push({ code: m.code, slot: id, msg: m.msg }); }); out[id] = { text: s.action.template_text, fallback: true, mark: mark }; }
    else out[id] = { text: txt.trim(), fallback: false };
  });
  Object.keys(slots || {}).forEach(function (k) { if (!known[k]) e.push({ code: 13, slot: k, msg: 'слот не з документа' }); });
  return { ok: e.length === 0, errors: e, slots: out };
}

// критерії 9 і 13 (рендер): перевірка вже зібраних повідомлень Telegram (вихід renderBrief)
function validateRender(doc, out) {
  var e = [], max = (doc.meta && doc.meta.visible_lines_max) || 12, all = (out.messages || []).join('\n');
  function bad(code, msg) { e.push({ code: code, msg: msg }); }
  if (!(out.messages && out.messages.length)) { bad(9, 'порожній рендер'); return e; }
  if (out.head_visible_lines > max) bad(9, 'шапка ' + out.head_visible_lines + ' рядків > ' + max);
  out.messages.forEach(function (m, i) {
    if (m.length > 4000) bad(9, 'повідомлення ' + (i + 1) + ': ' + m.length + ' > 4000 символів Telegram');
    ['b', 'i', 'pre', 'blockquote'].forEach(function (g) {
      var o = (m.match(new RegExp('<' + g + '[ >]', 'g')) || []).length, c = (m.match(new RegExp('</' + g + '>', 'g')) || []).length;
      if (o !== c) bad(9, 'повідомлення ' + (i + 1) + ': незбалансований тег <' + g + '>');
    });
  });
  if (/🟡/.test(all)) bad(4, 'жовтий у рендері');
  if (/залишок/i.test(all)) bad(13, '«залишок» у рендері (п. 1)');
  if (/Звіти ПМів|Останній звіт/.test(all)) bad(10, 'блок звітів ПМів у рендері (п. 59)');
  if (!/Дані оновлено/.test(all)) bad(10, 'у шапці немає «Дані оновлено» (п. 26)');
  var pr = (doc.sections || []).filter(function (s) { return s.id === 'projects'; })[0];
  ((pr && pr.items) || []).forEach(function (p) { if (all.indexOf(p.project_id + ' ·') < 0) bad(3, 'проєкт ' + p.project_id + ' відсутній у «Усі проєкти»'); });
  var ac = (doc.sections || []).filter(function (s) { return s.id === 'actions'; })[0];
  ((ac && ac.items) || []).forEach(function (s) { if (s.action.proposal && all.indexOf('адресат запропоновано системою') < 0) bad(8, s.project_id + ': адресат за пропозицією без позначки'); });
  if (!/Стадій у переробці: \d+/.test(all)) bad(2, 'рядок Rework відсутній у рендері');
  if (out.fallback_items > 0 && all.indexOf('не пройшов перевірку якості') < 0) bad(9, 'запасний текст без позначки (п. 55)');
  return e;
}
// критерій 12: відповідь чату на «на що звернути увагу» проти того самого документа
function validateChat(doc, text) {
  var e = [], t = String(text || ''), allowed = {}, byId = {}, flagsOf = {};
  function bad(msg) { e.push({ code: 12, msg: msg }); }
  briefNumbers(JSON.stringify(doc, function (k, v) { return (k === 'doc_hash' || k === 'company_id') ? undefined : (typeof v === 'number' ? String(v) : v); })).forEach(function (n) { allowed[n] = 1; });
  ((doc.sections || []).filter(function (s) { return s.id === 'projects'; })[0] || { items: [] }).items.forEach(function (p) { byId[p.project_id] = p; flagsOf[p.project_id] = (p.flags || []).length; });
  (JSON.stringify(doc).match(/\d{4}-\d{2}-\d{2}/g) || []).forEach(function (d) { var q = d.split('-'); allowed[q[2] + '.' + q[1] + '.' + q[0]] = 1; allowed[q[2] + '.' + q[1]] = 1; });
  var ids = Object.keys(byId);
  briefNumbers(ids.reduce(function (a, id) { return a.split(id).join(''); }, t)).forEach(function (n) { if (!allowed[n]) bad('число ' + n + ' немає в документі брифінгу'); });
  t.split('\n').forEach(function (line) {
    ids.forEach(function (id) {
      if (line.indexOf(id) < 0) return;
      var p = byId[id];
      if (p.color === 'red' && /🟢/.test(line)) bad(id + ': у чаті 🟢, у документі red');
      if (p.color === 'green' && /🔴|⛔/.test(line)) bad(id + ': у чаті 🔴, у документі green');
      if (/без критичних сигналів/i.test(line) && (flagsOf[id] > 0 || p.group === 'deviation')) bad(id + ': «без критичних сигналів», а в документі відхилення');
    });
  });
  var m, re = /(\d+)\s+проєкт/g, tot = doc.meta.projects_total, c = doc.counts || {}, okN = {};
  okN[tot] = 1; ['groups', 'status'].forEach(function (k) { Object.keys(c[k] || {}).forEach(function (kk) { okN[c[k][kk]] = 1; }); });
  var re2 = /проєкт\S*:?\s*(\d+)/gi, cn = []; while ((m = re.exec(t)) !== null) cn.push(m[1]); while ((m = re2.exec(t)) !== null) cn.push(m[1]);
  cn.forEach(function (x) { m = [0, x]; if (!okN[Number(m[1])]) bad('«' + m[1] + ' проєктів» не збігається з лічильниками документа'); });
  return e;
}
// п. 55: повернення моделі з переліком помилок
function buildRetryPrompt(errors) {
  var by = {};
  (errors || []).forEach(function (x) { var k = x.slot || 'документ'; (by[k] = by[k] || []).push(x.msg); });
  var lines = Object.keys(by).map(function (k) { return '- ' + k + ': ' + by[k].join('; '); });
  return 'Перевірка не пройшла. Виправ лише зазначені слоти й поверни той самий JSON повністю. Не додавай чисел, назв, порівнянь, емодзі та розмітки, яких немає у вхідних даних. Помилки:\n' + lines.join('\n');
}
function buildOperatorAlert(doc, errors, attempts) {
  var slots = {}; (errors || []).forEach(function (x) { if (x.slot) slots[x.slot] = 1; });
  var items = ((doc.sections || []).filter(function (s) { return s.id === 'actions'; })[0] || { items: [] }).items;
  var bad = items.filter(function (s) { return slots[s.action.slot.id]; }).map(function (s) { return s.project_id; });
  return 'ARCHI · брифінг за ' + doc.meta.as_of + ': відповідь моделі не пройшла перевірку якості після ' + attempts + ' ' + (attempts === 1 ? 'спроби' : 'спроб') +
    '. Власнику надіслано запасний шаблонний текст з позначкою. Слотів із запасним текстом: ' + Object.keys(slots).length + ' з ' + items.length +
    (bad.length ? ' (' + bad.join(', ') + ')' : '') + '. Перша помилка: ' + ((errors && errors[0]) ? errors[0].msg : 'не вказано') + '.';
}
// Крок автомата: accept | repair | fallback. attempt = скільки повторів до моделі вже зроблено (0 після першої відповіді). Максимум повторів — opts.maxRepairs (за замовчуванням 2: [Припущення]).
function nextStep(doc, slots, attempt, opts) {
  var max = (opts && typeof opts.maxRepairs === 'number') ? opts.maxRepairs : 2;
  var r = validateSlots(doc, slots, opts);
  if (r.ok) return { action: 'accept', slots: r.slots, errors: [], attempts: attempt + 1 };
  if (attempt < max) return { action: 'repair', slots: r.slots, errors: r.errors, prompt: buildRetryPrompt(r.errors), attempts: attempt + 1 };
  return { action: 'fallback', slots: r.slots, errors: r.errors, alert: buildOperatorAlert(doc, r.errors, attempt + 1), attempts: attempt + 1 };
}
// </validate>
if (typeof module !== 'undefined') module.exports = { validateDoc: validateDoc, validateSlots: validateSlots, briefNumbers: briefNumbers, validateRender: validateRender, validateChat: validateChat, buildRetryPrompt: buildRetryPrompt, buildOperatorAlert: buildOperatorAlert, nextStep: nextStep, hasEmoji: hasEmoji };
