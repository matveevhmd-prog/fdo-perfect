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
var BR = { MINUS: String.fromCharCode(8722) };
function brEsc(s) { return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); }
function brD(s) { var m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] + '.' + m[0] : String(s); }
function brDm(s) { var m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] : String(s); }
function brSp(n) { return String(Math.abs(Math.round(Number(n)))).replace(/\B(?=(\d{3})+(?!\d))/g, ' '); }
function brSgn(n) { return (Number(n) < 0 ? '🔴 ' + BR.MINUS : '🟢 +') + brSp(n); }
function brPc(v) { return String(Math.round(Number(v) * 10) / 10).replace('.', ','); }
function brSgp(v) { var r = Math.round(Number(v) * 10) / 10; return (r < 0 ? '🔴 ' + BR.MINUS : '🟢 +') + brPc(Math.abs(r)); }
function brPlural(n, a, b, c) { var k = n % 100, d = n % 10; return (k > 10 && k < 20) ? c : d === 1 ? a : (d >= 2 && d <= 4) ? b : c; }
var BR_FLAG = { blocker: 'блокер', sub_blocked: 'субпідрядник', etc_red: 'ETC', rent_below: 'рентабельність', client_unpaid: 'не оплачено', rework: 'Rework' };
var BR_PAYER = { customer: 'Оплачує замовник', owner_funded: 'За гроші власника', undetermined: 'Ще не звірено' };
var BR_ROLE = { 'ПМ проєкту': 'ПМ проєкту', 'Власник': 'власник' };
function brLine(l) {
  var t = String(l.text);
  if (l.color !== 'red' && l.color !== 'green') return '• ' + brEsc(t);
  var em = l.color === 'red' ? '🔴 ' : '🟢 ', i = t.indexOf(': ');
  return '• ' + brEsc(i >= 0 ? t.slice(0, i + 2) + em + t.slice(i + 2) : em + t);
}
function brRow(doc, ref) { return ((doc.sections[0] || {}).rows || []).filter(function (r) { return r.ref === ref; }); }
function brHeadLines(doc) {
  var m = doc.meta, p = brRow(doc, 'P-05')[0], pr = brRow(doc, 'P-11'), c = brRow(doc, 'P-07')[0], k = brRow(doc, 'P-04')[0];
  var rw = doc.sections[1], n = rw.zero ? 0 : rw.items.length;
  var L = ['📋 <b>Ранковий брифінг · ' + brD(m.as_of) + '</b>', 'Дані оновлено: ' + brD(m.data_date || m.as_of)];
  L.push('Прибуток, план: ' + brSp(p.plan) + ' грн', 'Прибуток, прогноз: ' + brSp(p.forecast) + ' грн', 'Прибуток, різниця: ' + brSgn(p.diff) + ' грн');
  pr.forEach(function (r) { L.push(r.label + ': ' + r.n + ', разом ' + brSgn(r.sum) + ' грн'); });
  L.push('Рентабельність від контракту, різниця з планом: ' + brSgp(c.diff_pp) + ' п.п.', 'Рентабельність від собівартості, різниця з планом: ' + brSgp(k.diff_pp) + ' п.п.');
  L.push('Стадій у переробці: ' + n);
  return L;
}
function brDetails(doc) {
  var ls = ['<b>Деталі</b>']; // п. 59 (04.12.2026): блоку «Звіти ПМів» і дати звіту ПМа немає; у шапці лише «Дані оновлено» (п. 26)
  [['Рентабельність від контракту', 'прибуток ÷ ціна контракту', brRow(doc, 'P-07')[0]], ['Рентабельність від собівартості', 'прибуток ÷ собівартість', brRow(doc, 'P-04')[0]]].forEach(function (x) {
    var r = x[2]; ls.push('', '<b>' + x[0] + '</b>', '<i>' + x[1] + '</i>', '• Прогноз: ' + brPc(r.forecast_pct) + '%', '• План проєктів: ' + brPc(r.plan_pct) + '%', '• Ціль бюро: ' + brPc(r.target_pct) + '%',
      '• Різниця з планом проєктів: ' + brSgp(r.diff_pp) + ' п.п.', '• Різниця з ціллю бюро: ' + brSgp(r.diff_target_pp) + ' п.п.');
  });
  var nf = ((doc.sections[0].rows || []).filter(function (r) { return r.no_forecast; })[0] || {}).no_forecast || [];
  if (nf.length) ls.push('', 'Без прогнозу: ' + nf.map(brEsc).join(', '));
  var rw = doc.sections[1];
  if (!rw.zero) {
    ls.push('', '<b>Rework</b> (стадія була 100%, пізніший звіт нижче)');
    rw.items.forEach(function (r) {
      ls.push('🔴 ' + brEsc(r.project_id) + ' · стадія ' + brEsc(r.stage), '• Готовність: було ' + brPc(r.ready_before) + '%, зараз ' + brPc(r.ready_now) + '%', '• Години після повернення: ' + brPc(r.hours_after),
        '• Вартість: ' + brSp(r.cost_uah) + ' грн', '• Хто платить: ' + (BR_PAYER[r.payer] || BR_PAYER.undetermined));
    });
  }
  return ls.join('\n');
}
function brAll(doc) {
  var ls = doc.sections[2].items.map(function (d) {
    var id = brEsc(d.project_id);
    if (d.group === 'in_plan') return '🟢 ' + id + ' · в межах плану';
    if (d.group === 'no_forecast') return '🔴 ' + id + ' · без прогнозу';
    var fl = (d.flags || []).map(function (f) { return BR_FLAG[f]; }).filter(Boolean).join(', ');
    return (d.color === 'green' ? '🟢 ' : '🔴 ') + id + ' · різниця ' + (Number(d.profit_diff) < 0 ? BR.MINUS : '+') + brSp(d.profit_diff) + ' грн' + (fl ? ' · ' + fl : '');
  });
  return '<b>Усі проєкти (' + ls.length + ')</b>\n' + ls.join('\n');
}
function brActionLabel(a) {
  var who = BR_ROLE[a.to_role] || a.to_role || 'ПМ проєкту';
  if (a.type === 'call') return '📞 <b>Дзвінок · тези:</b>';
  if (a.type === 'propose') return '🎯 <b>Пропозиція · ' + brEsc(who) + ' готує варіанти й телефонує вам:</b>' + (a.proposal ? '\n(адресат запропоновано системою — підтвердіть або виправте)' : '');
  return '🎯 <b>Доручення · ' + brEsc(who) + ':</b>' + (a.proposal ? '\n(адресат запропоновано системою — підтвердіть або виправте)' : '');
}
function brStory(s, text) {
  var out = (s.marker === 'blocked' ? '⛔' : '🔴') + ' <b>' + s.rank + '. ' + brEsc(s.project_id) + ': ' + brEsc(s.headline) + '</b>';
  if (s.insight.length) out += '\n<b>Insight</b>\n' + s.insight.map(brLine).join('\n');
  if (s.see_rework) out += '\n• Факти переробки — в блоці Rework';
  if (s.impact.length) out += '\n<b>Impact</b>\n' + s.impact.map(brLine).join('\n');
  return out + '\n' + brActionLabel(s.action) + '\n<pre>' + brEsc(text) + '</pre>';
}
// slotsRes = результат validateSlots(doc, slots).slots: { 'story-1': { text, fallback, mark } }
function renderBrief(doc, slotsRes) {
  var act = doc.sections[3], head = brHeadLines(doc), blocks = [], rank = act.items.length, fb = 0;
  act.items.forEach(function (s) {
    var r = slotsRes[s.action.slot.id] || { text: s.action.template_text, fallback: true, mark: '⚠️ не пройшов перевірку якості' };
    if (r.fallback) fb += 1;
    blocks.push(brStory(s, r.text) + (r.fallback ? '\n<i>' + brEsc(r.mark) + '</i>' : ''));
  });
  (doc.group_actions || []).forEach(function (a) {
    rank += 1;
    if (a.kind === 'acts_group') {
      blocks.push('🔴 <b>' + rank + '. ПМам: прострочені акти — ' + a.count + '</b>\n<b>Insight</b>\n• Прострочено актів за графіком: ' + a.count + '\n• Сума: ' + brSp(a.total_amount) + ' грн\n<b>Impact</b>\n• ' + brEsc(a.comment) + '\n🎯 <b>Доручення · усім ПМам:</b>\n<pre>' + brEsc(a.action.template_text) + '</pre>');
    } else {
      blocks.push('❓ <b>' + rank + '. ПМам: здати тижневий звіт — ' + a.count + ' ' + brPlural(a.count, 'проєкт', 'проєкти', 'проєктів') + '</b>\n<b>Insight</b>\n• Немає звіту за тиждень ' + brD(a.week_start) + '\n<b>Impact</b>\n• Немає свіжих даних для контролю стану проєктів\n🎯 <b>Доручення · усім ПМам:</b>\n<pre>' + brEsc(a.action.template_text) + '</pre>');
    }
  });
  var tl = act.tail || { waiting: [], other: [] };
  if (tl.waiting.length) blocks.push('<b>Чекає вашого рішення</b>\n' + tl.waiting.map(function (w) { return '• ' + brEsc(w.project_id) + ': ПМ питає «' + brEsc(w.quote) + '» (звіт ' + brD(w.week_start) + ')'; }).join('\n'));
  if (tl.other.length) blocks.push('<b>Не потребує вашої участі</b>\n' + tl.other.map(function (w) { return '• ' + brEsc(w.project_id) + ': «' + brEsc(w.quote) + '» — ' + brEsc(BR_ROLE[w.to_role] || w.to_role) + ' (звіт ' + brD(w.week_start) + ')'; }).join('\n'));
  var top = head.join('\n') + '\n<blockquote expandable>' + brDetails(doc) + '</blockquote>\n<blockquote expandable>' + brAll(doc) + '</blockquote>';
  var first = blocks.length ? top + '\n\n<b>План дій на день</b>' : top + '\n\n<b>План дій на день</b>\n• Критичних дій на сьогодні немає';
  var msgs = [], cur = first;
  blocks.forEach(function (b) { if ((cur.length + 2 + b.length) > 3700) { msgs.push(cur); cur = b; } else cur = cur + '\n\n' + b; });
  msgs.push(cur);
  return { messages: msgs, fallback_items: fb, head_visible_lines: head.length + 2 };
}
// запит до моделі: лише слоти (тексти дій); числа/адресат/тип — з документа
function buildLlmRequest(doc, model) {
  var items = doc.sections[3].items.map(function (s) {
    return { id: s.action.slot.id, project_id: s.project_id, headline: s.headline, insight: s.insight.map(function (l) { return l.text; }), impact: s.impact.map(function (l) { return l.text; }),
      action: { type: s.action.type, to_role: s.action.to_role }, template: s.action.template_text, max_len: s.action.slot.max_len };
  });
  var SYSTEM = [
    'Ти — начальник штабу власника архітектурної компанії. Власник не читає пояснень, він виконує. Ти пишеш лише текст повідомлення (message), яке власник скопіює й надішле адресату, або тези дзвінка.',
    '',
    'Вхід: JSON {today, items}. Кожен item: id, project_id, headline, insight[], impact[] (єдине джерело чисел і дат), action {to_role — кому, type — тип дії}, template (базова редакція), max_len.',
    '',
    'Завдання: для КОЖНОГО item, з тим самим id, напиши message не довше max_len символів (покращ template, не міняючи фактів):',
    '  command — наказ адресату (action.to_role) від першої особи власника: що зробити до наступної наради.',
    '  propose — прохання адресату підготувати два варіанти рішення з цифрами і зателефонувати власнику до наступної наради; власник підтвердить або спростує.',
    '  call — тези дзвінка власника: 2–3 пункти, кожен з нового рядка, початок «— ». Що сказати, що отримати у відповідь (рішення або дата).',
    '',
    'Жорсткі правила:',
    '1. Числа, суми, дати, номери проєктів — лише з insight, impact, headline, template і project_id цього item. Не обчислюй нових чисел (різниць, відсотків, пунктів).',
    '2. Не здогадуйся про причини. Не оцінюй людей. Не вводь назв показників, яких немає у вході.',
    '3. Терміни: ETC (ніколи не «залишок»), ПМ, акт, субпідрядник. Фіндиректору дій не давай. Класичні терміни EVM (CPI, SPI, EAC тощо) не використовуй.',
    '4. Без markdown, HTML, емодзі і посилань. Не вказуй годин доби й дат, яких немає у вході: термін — «до наступної наради».',
    '5. Якщо даних замало, message починається з «Уточнити:» і містить питання адресату.',
    '',
    'Вихід: лише JSON без пояснень і без ```:',
    '{"items":[{"id":"story-1","message":"..."}]}'
  ].join(String.fromCharCode(10));
  return JSON.stringify({ model: model || 'claude-sonnet-4-6', max_tokens: 3000, temperature: 0.2, system: SYSTEM, messages: [{ role: 'user', content: JSON.stringify({ today: brD(doc.meta.as_of), items: items }) }] });
}
function parseLlmSlots(content) {
  try {
    var t = (Array.isArray(content) ? content : []).filter(function (c) { return c.type === 'text'; }).map(function (c) { return c.text; }).join('').trim();
    t = t.replace(/^```(?:json)?/i, '').replace(/```$/, '').trim();
    var p = JSON.parse(t), out = {};
    (p.items || []).forEach(function (x) { if (x && typeof x.id === 'string') out[x.id] = x.message; });
    return out;
  } catch (e) { return null; }
}
// повтор до моделі зі списком помилок (п. 55); body попередньої спроби + відповідь + помилки
function buildRepairRequest(prevBody, llmText, errors) {
  var b = JSON.parse(prevBody);
  b.messages = b.messages.concat([{ role: 'assistant', content: String(llmText) }, { role: 'user', content: 'Перевірка не пройшла. Виправ лише зазначені слоти й поверни той самий JSON повністю. Помилки: ' + JSON.stringify(errors.map(function (e) { return { id: e.slot, msg: e.msg }; })) }]);
  return JSON.stringify(b);
}
var c = $('Build LLM Request').item.json;
try { var rp = $('Build Repair Request').item.json; if (rp && rp.attempt > c.attempt) c = rp; } catch (e) {}
var doc = c.doc, arr = Array.isArray($json.content) ? $json.content : [];
var llmText = arr.filter(function (x) { return x.type === 'text'; }).map(function (x) { return x.text; }).join('');
var slots = parseLlmSlots(arr) || {};
var dv = validateDoc(doc), sv = validateSlots(doc, slots), errors = dv.concat(sv.errors);
var retry = !sv.ok && c.attempt < 1;
var out = renderBrief(doc, sv.slots);
var llmErr = ($json && $json.error) ? String($json.error.description || $json.error.message || '').slice(0, 140) : '';
return { json: { chat_id: c.chat_id, company_id: c.company_id, force: c.force, doc: doc, body: c.body, attempt: c.attempt, llm_text: llmText, errors: errors, retry: retry,
  text: out.messages[0], more: out.messages.slice(1), fallback_items: out.fallback_items, llm_ok: sv.ok, llm_error: llmErr, doc_errors: dv.length } };
