const src = $('Build LLM Request').item.json;
const brief = src.brief || {};
const stories = Array.isArray(src.stories) ? src.stories : [];
const esc = function (s) { return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); };
const fmtD = function (s) { const m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] + '.' + m[0] : String(s); };
const MINUS = String.fromCharCode(8722);
const sp = function (n) { return String(Math.abs(Math.round(Number(n)))).replace(/\B(?=(\d{3})+(?!\d))/g, ' '); };
const money = function (n) { return (Number(n) < 0 ? MINUS : '') + sp(n); };
const sgn = function (n) { return (Number(n) < 0 ? '🔴 ' + MINUS : '🟢 +') + sp(n); };
const num1 = function (v) { return String(Math.round(Number(v) * 10) / 10).replace('.', ','); };
const PAYER = { customer: 'Оплачує замовник', owner_funded: 'За гроші власника', undetermined: 'Ще не звірено' };
const ROLE = { 'ПМ проєкту': 'ПМ проєкту', 'Власник': 'власник', 'Фіндиректор': 'ПМ проєкту' };

let parsed = null;
try {
  const arr = Array.isArray($json.content) ? $json.content : [];
  let t = arr.filter(function (c) { return c.type === 'text'; }).map(function (c) { return c.text; }).join('').trim();
  t = t.replace(/^```(?:json)?/i, '').replace(/```$/, '').trim();
  parsed = JSON.parse(t);
} catch (e) { parsed = null; }
const llmItems = parsed && Array.isArray(parsed.items) ? parsed.items : [];

const ids = {};
(Array.isArray(brief.by_project) ? brief.by_project : []).forEach(function (p) { ids[p.project_id] = 1; });
const SPS = ' ' + String.fromCharCode(160, 8239);
const NUM = new RegExp('\\d+(?:[' + SPS + ']\\d{3})*(?:[.,]\\d+)*', 'g');
const norm = function (t) { return t.replace(new RegExp('[' + SPS + ']', 'g'), '').replace(/,/g, '.').replace(new RegExp(MINUS, 'g'), ''); };
const tokens = function (s) { return (String(s).match(NUM) || []).map(norm); };
const strip = function (s) {
  let t = String(s);
  Object.keys(ids).forEach(function (id) { t = t.split(id).join(' '); });
  return t.replace(/\b\d{1,2}:\d{2}\b/g, ' ').replace(/1×1/g, ' ').replace(/(^|\s)\d\)/g, ' ');
};
const allowedFrom = function (text) {
  const set = {}; const nums = {};
  const add = function (tk) { set[tk] = 1; if ((tk.match(/\./g) || []).length <= 1 && isFinite(parseFloat(tk))) nums[parseFloat(tk)] = 1; };
  tokens(text).forEach(function (tk) { add(tk); const m = /^(\d{2})\.(\d{2})\.\d{4}$/.exec(tk); if (m) add(m[1] + '.' + m[2]); });
  add('10'); add('2');
  return { set: set, nums: nums };
};
const numbersOk = function (text, al) {
  return tokens(strip(text)).every(function (tk) {
    if (al.set[tk]) return true;
    return (tk.match(/\./g) || []).length <= 1 && isFinite(parseFloat(tk)) && al.nums[parseFloat(tk)] === 1;
  });
};

const HEAD = {
  rework: function (s) { return 'переробка стадії ' + s.facts_raw.stage; },
  burn: function () { return 'команда працює за ваші гроші'; },
  blocker: function (s) { return 'проєкт стоїть ' + s.facts_raw.days + ' дн.'; },
  sub_blocked: function () { return 'субпідрядник блокує роботу'; },
  pm_escalation: function () { return 'ПМ передав питання вам'; },
  client_unpaid: function (s) { return 'клієнт не оплатив ' + money(s.facts_raw.unpaid) + ' грн'; },
  etc_red: function () { return 'ETC_прогноз більший за ETC_факт'; },
  rent_below: function () { return 'прогноз прибутку нижче плану'; },
  doc_deadline: function () { return 'дедлайн документації'; },
  forecast_missing: function () { return 'немає прогнозу ПМа'; }
};
const insightLines = function (s) {
  const f = s.facts_raw || {}; const L = [];
  if (s.primary === 'rework') {
    L.push('Стадія ' + f.stage + ': готовність було ' + num1(f.ready_before) + '%, зараз ' + num1(f.ready_now) + '%');
    L.push('Години після повернення: ' + num1(f.hours_after));
    L.push('Вартість: ' + sp(f.cost_uah) + ' грн');
    L.push('Хто платить: ' + (PAYER[f.payer] || PAYER.undetermined));
  } else if (s.primary === 'burn') {
    L.push('Між звітами ' + fmtD(f.prev_week) + ' і ' + fmtD(f.week_start) + ':');
    L.push('Готовність: +' + num1(f.d_ready_pp) + ' п.п.');
    L.push('Години команди: ' + num1(f.hours));
    L.push('Бюджет приросту ÷ витрати: 🔴 ' + String(Number(f.idx).toFixed(2)).replace('.', ',') + ' (план = 1,00)');
  } else if (s.primary === 'blocker') {
    L.push('Стоїть з ' + fmtD(f.since) + ' (' + f.days + ' дн.)');
    if (Array.isArray(f.types) && f.types.length) L.push('Причина: ' + f.types.join(', '));
    if (f.need) L.push('Слова ПМа: «' + f.need + '»');
  } else if (s.primary === 'pm_escalation' || s.primary === 'sub_blocked') {
    L.push('Слова ПМа: «' + f.quote + '» (звіт ' + fmtD(f.week_start) + ')');
  } else if (s.primary === 'client_unpaid') {
    L.push('Виконано: ' + sp(f.executed) + ' грн');
    L.push('Отримано: ' + sp(f.received) + ' грн');
    L.push('Не оплачено: ' + sp(f.unpaid) + ' грн (' + f.pct_contract + '% ціни)');
  } else if (s.primary === 'etc_red') {
    L.push('ETC_факт: ' + num1(f.etc_fact) + ' год');
    L.push('ETC_прогноз: ' + num1(f.etc_forecast) + ' год');
  } else if (s.primary === 'rent_below') {
    L.push('Рентабельність, план: ' + num1(f.plan_pct) + '%');
    L.push('Рентабельність, прогноз: ' + num1(f.forecast_pct) + '%');
  }
  if (s.ev_quote && s.primary !== 'pm_escalation' && s.primary !== 'sub_blocked' && s.ev_quote.quote) L.push('Слова ПМа: «' + s.ev_quote.quote + '» (звіт ' + fmtD(s.ev_quote.week_start) + ')');
  if (s.primary !== 'client_unpaid' && s.unpaid) L.push('Не оплачено клієнтом: ' + sp(s.unpaid.unpaid) + ' грн (' + s.unpaid.pct_contract + '% ціни)');
  return L;
};
const impactLines = function (s) {
  const L = [];
  if (s.s3 && s.s3.plan !== undefined) {
    L.push('Прибуток, план: ' + money(s.s3.plan) + ' грн');
    L.push('Прибуток, прогноз: ' + money(s.s3.forecast) + ' грн');
    L.push('Різниця: ' + sgn(s.s3.diff) + ' грн');
  }
  if (s.primary === 'burn' && s.p10 && Number(s.p10.owner_money_uah) > 0) L.push('За ваші гроші за цей період: ' + sp(s.p10.owner_money_uah) + ' грн');
  if (s.act) L.push('Акт ' + s.act.stage + ': ' + sp(s.act.amount) + ' грн, прострочено ' + Math.abs(Number(s.act.days_to)) + ' дн. — ' + s.act.comment);
  return L;
};
const fallbackMsg = function (s) {
  const p = s.project_id; const f = s.facts_raw || {}; const pu = s.advice.purpose || '';
  if (s.primary === 'rework') return 'По ' + p + ' стадію ' + f.stage + ' повернено: було ' + num1(f.ready_before) + '%, зараз ' + num1(f.ready_now) + '%, після повернення ' + num1(f.hours_after) + ' год на ' + sp(f.cost_uah) + ' грн. Підготуйте два варіанти: Додаткова угода із замовником або за гроші власника. Зателефонуйте мені до наступної наради.';
  if (s.primary === 'burn') return 'По ' + p + ' між звітами ' + fmtD(f.prev_week) + ' і ' + fmtD(f.week_start) + ' команда витратила ' + num1(f.hours) + ' год, готовність зросла на ' + num1(f.d_ready_pp) + ' п.п. Звірте зауваження з ТЗ: що було в ТЗ, що ні, з пунктом. Підготуйте два варіанти і зателефонуйте мені до наступної наради. Я підтверджу або спростую.';
  if (s.primary === 'blocker') return pu === 'blocker_customer' ? '— Проєкт ' + p + ' стоїть ' + f.days + ' дн., очікуємо ваше рішення.\n— Прошу назвати дату рішення.' : 'Проєкт ' + p + ' стоїть ' + f.days + ' дн. Підготуй два варіанти розблокування з цифрами і зателефонуй мені до наступної наради. Я підтверджу або спростую.';
  if (s.primary === 'pm_escalation') return '— ПМ по ' + p + ' передав питання: ' + String(f.quote || '').slice(0, 120) + '\n— Що саме потрібно від мене, рішення і дата?';
  if (s.primary === 'sub_blocked') return 'У звіті ПМа по ' + p + ' проблема з підрядником. З’ясуй причину і назви дату рішення. Відповідь до наступної наради.';
  if (s.primary === 'client_unpaid') return 'По ' + p + ' не оплачено ' + sp(f.unpaid) + ' грн. З’ясуй причину і назви дату оплати. Відповідь до наступної наради.';
  if (s.primary === 'etc_red') return 'По ' + p + ' ETC_прогноз перевищує ETC_факт. Підготуй причини і два варіанти, як повернути прогноз у межі, та зателефонуй мені до наступної наради.';
  return 'По ' + p + ' прогноз прибутку нижче плану. Підготуй причини і два варіанти дій та зателефонуй мені до наступної наради. Я підтверджу або спростую.';
};
let fb = 0;
const msgOf = function (s) {
  const c = llmItems.find(function (x) { return x && x.rank === s.rank; });
  if (c && typeof c.message === 'string' && c.message.trim() && c.message.length <= 380 && !/залишок/i.test(c.message)) {
    const foreign = Object.keys(ids).some(function (id) { return id !== s.project_id && c.message.indexOf(id) >= 0; });
    const al = allowedFrom(JSON.stringify(s.facts) + ' ' + insightLines(s).concat(impactLines(s)).join(' '));
    if (!foreign && numbersOk(c.message, al)) return c.message;
  }
  fb += 1;
  return fallbackMsg(s);
};
const actionLabel = function (s) {
  const a = s.advice || {}; const who = ROLE[a.to_role] || a.to_role || 'ПМ проєкту';
  if (a.action_type === 'call') return '📞 <b>Дзвінок · тези:</b>';
  if (a.action_type === 'propose') return '🎯 <b>Пропозиція · ' + esc(who) + ' готує варіанти й телефонує вам:</b>' + (a.proposal ? '\n(адресат запропоновано системою — підтвердіть або виправте)' : '');
  return '🎯 <b>Доручення · ' + esc(who) + ':</b>';
};
const bullets = function (L) { return L.map(function (x) { return '• ' + esc(x); }).join('\n'); };
const blocks = stories.map(function (s) {
  const em = s.primary === 'blocker' ? '⛔' : '🔴';
  const h = (HEAD[s.primary] || HEAD.rent_below)(s);
  return em + ' <b>' + s.rank + '. ' + esc(s.project_id) + ': ' + esc(h) + '</b>\n<b>Insight</b>\n' + bullets(insightLines(s)) + '\n<b>Impact</b>\n' + bullets(impactLines(s)) + '\n' + actionLabel(s) + '\n<pre>' + esc(msgOf(s)) + '</pre>';
});
const groups = Array.isArray(src.groups) ? src.groups : [];
let rank = stories.length;
groups.forEach(function (a) {
  const f = a.facts || {}; const its = Array.isArray(f.items) ? f.items : [];
  rank += 1;
  if (a.kind === 'acts_group') {
    const ls = its.map(function (x) { return '• ' + x.project_id + ' · ' + x.stage + ' · ' + sp(x.amount) + ' грн · ' + x.days_over + ' дн.'; });
    blocks.push('🔴 <b>' + rank + '. ПМам: прострочені акти — ' + f.count + '</b>\n<b>Insight</b>\n• Прострочено актів за графіком: ' + f.count + '\n• Сума: ' + sp(f.total_amount) + ' грн\n<b>Impact</b>\n• ' + esc(f.comment) + '\n🎯 <b>Доручення · усім ПМам:</b>\n<pre>' + esc('Колеги, до наступної наради по кожному акту: акт подано замовнику — так чи ні; якщо ні — чого бракує і хто відповідає.\n' + ls.join('\n')) + '</pre>');
  } else {
    const ps = its.map(function (x) { return '• ' + x.project_id; });
    blocks.push('❓ <b>' + rank + '. ПМам: здати тижневий звіт — ' + f.count + ' проєктів</b>\n<b>Insight</b>\n• Немає звіту за тиждень ' + fmtD(f.week_start) + '\n<b>Impact</b>\n• Немає свіжих даних для контролю стану проєктів\n🎯 <b>Доручення · усім ПМам:</b>\n<pre>' + esc('Колеги, до наступної наради здайте тижневий звіт за тиждень ' + fmtD(f.week_start) + ' по проєктах:\n' + ps.join('\n')) + '</pre>');
  }
});
const waiting = Array.isArray(src.waiting) ? src.waiting : [];
const other = Array.isArray(src.other) ? src.other : [];
const tail = [];
if (waiting.length) tail.push('<b>Чекає вашого рішення</b>\n' + waiting.map(function (w) { return '• ' + esc(w.project_id) + ': ПМ питає «' + esc(w.quote) + '» (звіт ' + fmtD(w.week_start) + ')'; }).join('\n'));
if (other.length) tail.push('<b>Не потребує вашої участі</b>\n' + other.map(function (w) { return '• ' + esc(w.project_id) + ': «' + esc(w.quote) + '» — ' + esc(ROLE[w.to_role] || w.to_role) + ' (звіт ' + fmtD(w.week_start) + ')'; }).join('\n'));
const asOf = brief.data_updated_at ? fmtD(String(brief.data_updated_at).slice(0, 10)) : fmtD(brief.as_of);
const head = '📋 <b>Ранковий брифінг · ' + fmtD(brief.as_of) + '</b>\nДані оновлено: ' + asOf + '\n\n<b>План дій на день</b>';
const all = blocks.concat(tail);
const more = [];
let cur = '';
all.forEach(function (b) {
  if (cur && (cur.length + 2 + b.length) > 3700) { more.push(cur); cur = b; } else { cur = cur ? cur + '\n\n' + b : b; }
});
if (cur) more.push(cur);
const llmErr = ($json && $json.error) ? String($json.error.description || $json.error.message || '').slice(0, 140) : '';
const text = all.length ? head : head + '\n\n• Критичних дій на сьогодні немає';
return { json: { chat_id: src.chat_id, company_id: src.company_id, force: src.force, text: text, more: more, llm_ok: !!parsed, llm_error: llmErr, fallback_items: fb, actions_count: blocks.length } };
