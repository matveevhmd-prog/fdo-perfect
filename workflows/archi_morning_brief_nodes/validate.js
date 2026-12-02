const src = $('Build LLM Request').item.json;
const brief = src.brief || {};
const actions = Array.isArray(brief.actions) ? brief.actions : [];
const itemsFmt = src.items_fmt || [];
const esc = function (s) { return String(s == null ? '' : s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); };
const fmtD = function (s) { const m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] + '.' + m[0] : String(s); };

let parsed = null;
try {
  const arr = Array.isArray($json.content) ? $json.content : [];
  let t = arr.filter(function (c) { return c.type === 'text'; }).map(function (c) { return c.text; }).join('').trim();
  t = t.replace(/^```(?:json)?/i, '').replace(/```$/, '').trim();
  parsed = JSON.parse(t);
} catch (e) { parsed = null; }
const llmItems = parsed && Array.isArray(parsed.items) ? parsed.items : [];

const GROUPK = { acts_group: 1, reports_group: 1 };
const ids = {};
actions.forEach(function (a) { if (a.project_id) ids[a.project_id] = 1; });
const SPS = ' ' + String.fromCharCode(160, 8239);
const NUM = new RegExp('\\d+(?:[' + SPS + ']\\d{3})*(?:[.,]\\d+)*', 'g');
const norm = function (t) { return t.replace(new RegExp('[' + SPS + ']', 'g'), '').replace(/,/g, '.'); };
const tokens = function (s) { return (String(s).match(NUM) || []).map(norm); };
const strip = function (s) {
  let t = String(s);
  Object.keys(ids).forEach(function (id) { t = t.split(id).join(' '); });
  return t.replace(/\b\d{1,2}:\d{2}\b/g, ' ').replace(/1×1/g, ' ').replace(/(^|\s)\d\)/g, ' ');
};
const allowedFor = function (fa) {
  const set = {}; const nums = {};
  const add = function (tk) { set[tk] = 1; if ((tk.match(/\./g) || []).length <= 1 && isFinite(parseFloat(tk))) nums[parseFloat(tk)] = 1; };
  tokens(JSON.stringify(fa.facts)).forEach(function (tk) {
    add(tk);
    const m = /^(\d{2})\.(\d{2})\.\d{4}$/.exec(tk);
    if (m) { add(m[1] + '.' + m[2]); }
  });
  add('10');
  return { set: set, nums: nums };
};
const numbersOk = function (text, al) {
  return tokens(strip(text)).every(function (tk) {
    if (al.set[tk]) return true;
    return (tk.match(/\./g) || []).length <= 1 && isFinite(parseFloat(tk)) && al.nums[parseFloat(tk)] === 1;
  });
};
const itemOk = function (it, a, fa) {
  if (!it || it.rank !== a.rank) return false;
  const keys = ['headline', 'insight', 'impact', 'message'];
  if (keys.some(function (k) { return typeof it[k] !== 'string' || !it[k].trim(); })) return false;
  if (it.headline.length > 90 || it.insight.length > 140 || it.impact.length > 140 || it.message.length > 380) return false;
  const all = keys.map(function (k) { return it[k]; }).join(' | ');
  if (/залишок/i.test(all)) return false;
  const bad = Object.keys(ids).some(function (id) { return id !== a.project_id && all.indexOf(id) >= 0; });
  if (bad) return false;
  return numbersOk(all, allowedFor(fa));
};

const fallback = function (a, fa) {
  const f = fa.facts || {}; const p = a.project_id; const pu = (a.advice && a.advice.purpose) || '';
  if (pu === 'blocker_customer') return { headline: 'Зателефонувати замовнику по ' + p, insight: 'Проєкт ' + p + ' стоїть ' + f.days + ' дн. (з ' + f.since + ')', impact: f.need ? ('Потрібно від замовника: ' + f.need) : 'Без рішення замовника роботи по проєкту не рухаються', message: '— Проєкт ' + p + ' стоїть ' + f.days + ' дн., очікуємо ваше рішення.\n— Прошу назвати дату рішення.' };
  if (pu === 'blocker_money') return { headline: 'ПМу: зняти блок по ' + p, insight: 'Проєкт ' + p + ' стоїть ' + f.days + ' дн. (з ' + f.since + '), причина: гроші', impact: f.need ? ('Потрібно для розблокування: ' + f.need) : 'Бракує грошей на аванс чи оплату: роботи по проєкту не рухаються', message: 'Проєкт ' + p + ' стоїть ' + f.days + ' дн. через гроші. Підготуй два варіанти рішення з цифрами і зателефонуй мені до наступної наради. Я підтверджу або спростую.' };
  if (pu === 'blocker_people') return { headline: 'ПМу: запропонувати рішення по ресурсу для ' + p, insight: 'Проєкт ' + p + ' стоїть ' + f.days + ' дн. (з ' + f.since + '), причина: люди', impact: f.need ? ('Потрібно для розблокування: ' + f.need) : 'Бракує ресурсу: роботи по проєкту не рухаються', message: 'Проєкт ' + p + ' стоїть ' + f.days + ' дн. через ресурс. Підготуй два варіанти рішення і зателефонуй мені до наступної наради. Я підтверджу або спростую.' };
  if (pu === 'sub_payment') return { headline: 'ПМу: розібрати оплату підряднику по ' + p, insight: 'ПМ у звіті: ' + String(f.quote || '').slice(0, 90), impact: f.case === 'wait_advance' ? 'Субпідрядник не почав роботи: чекає аванс' : (f.case === 'unpaid_no_delivery' ? 'Субпідрядник не передає роботи без оплати' : 'Роботи субпідрядника по ' + p + ' під загрозою'), message: 'У звіті ПМа по ' + p + ' проблема з підрядником. З’ясуй причину і назви дату оплати. Відповідь до наступної наради.' };
  if (pu === 'act_overdue') return { headline: 'ПМу: з’ясувати прострочений акт по ' + p, insight: 'Акт ' + f.stage + ' по ' + p + ' на ' + f.amount + ' грн, дата за планом ' + f.date, impact: f.amount + ' грн не надійшли за планом', message: 'Акт ' + f.stage + ' по ' + p + ' на ' + f.amount + ' грн має дату ' + f.date + '. З’ясуй причину і назви дату оплати. Відповідь до наступної наради.' };
  if (pu === 'act_soon') return { headline: 'ПМу: підтвердити готовність акта по ' + p, insight: 'Акт ' + f.stage + ' по ' + p + ' за планом ' + f.date, impact: 'Акт на ' + f.amount + ' грн за планом ' + f.date, message: 'Акт ' + f.stage + ' по ' + p + ' за планом ' + f.date + '. Підтверди готовність до підписання. Відповідь до наступної наради.' };
  if (pu === 'rework') return { headline: 'ПМу й Комдиректору: розібрати переробку стадії ' + f.stage + ' по ' + p, insight: 'Стадія ' + f.stage + ' по ' + p + ': було ' + f.ready_before + '%, зараз ' + f.ready_now + '%', impact: 'Після повернення ' + f.hours_after + ' год, ' + f.cost_uah + ' грн; хто платить: ' + (f.payer || 'Ще не звірено'), message: 'По ' + p + ' стадію ' + f.stage + ' повернено: було ' + f.ready_before + '%, зараз ' + f.ready_now + '%, після повернення ' + f.hours_after + ' год на ' + f.cost_uah + ' грн. Підготуйте два варіанти: Додаткова угода із замовником або за гроші власника. Зателефонуйте мені до наступної наради.' };
  if (pu === 'doc_deadline') return { headline: 'ПМу: підтвердити видачу документації по ' + p, insight: 'Дедлайн ' + f.stage + ' по ' + p + ': ' + f.date, impact: 'Строк видачі ' + f.stage + ' — ' + f.date, message: 'Дедлайн документації ' + f.stage + ' по ' + p + ' — ' + f.date + '. Підтверди, що встигаємо. Відповідь до наступної наради.' };
  if (pu === 'meeting_action') return { headline: 'Нагадати про дію з наради по ' + p, insight: 'Дія з наради: ' + String(f.action || '').slice(0, 90), impact: 'Термін: ' + f.deadline, message: 'Дія з наради по ' + p + ': ' + String(f.action || '').slice(0, 120) + '. Термін ' + f.deadline + '. Підтверди виконання.' };
  if (pu === 'etc_over') return { headline: 'ПМу: розібрати перевищення ETC по ' + p, insight: 'ETC_прогноз більший за ETC_факт на ' + f.gap_hours + ' год', impact: 'Це ' + f.gap_pct_bac + '% від плану проєкту', message: 'По ' + p + ' ETC_прогноз перевищує ETC_факт на ' + f.gap_hours + ' год. Підготуй причини і два варіанти, як повернути прогноз у межі, та зателефонуй мені до наступної наради.' };
  if (pu === 'rent_below_plan') return { headline: 'ПМу: розібрати рентабельність по ' + p, insight: 'Рентабельність: план ' + f.plan_pct + '%, прогноз ' + f.forecast_pct + '%', impact: 'Прогноз нижче плану', message: 'По ' + p + ' прогноз рентабельності ' + f.forecast_pct + '% при плані ' + f.plan_pct + '%. Підготуй причини і два варіанти дій та зателефонуй мені до наступної наради.' };
  if (pu === 'forecast_missing') return { headline: 'ПМу: подати прогноз по ' + p, insight: 'Прогнозу рентабельності по ' + p + ' немає', impact: 'Немає ETC_прогноз від ПМа', message: 'По ' + p + ' немає прогнозу. Подай ETC_прогноз у тижневому звіті до наступної наради.' };
  if (pu === 'pm_escalation') return { headline: 'Розібрати питання, передане ПМом по ' + p, insight: 'ПМ передає питання власнику: ' + String(f.quote || '').slice(0, 90), impact: 'Питання поза повноваженнями ПМа: без рішення власника воно не рухається', message: '— ПМ по ' + p + ' передав питання: ' + String(f.quote || '').slice(0, 120) + '\n— Рішення і дата?' };
  if (pu === 'client_unpaid') return { headline: 'ПМу: з’ясувати оплату клієнтом по ' + p, insight: 'Виконано ' + f.executed + ' грн, отримано ' + f.received + ' грн', impact: 'Не оплачено ' + f.unpaid + ' грн (' + f.pct_contract + '% контракту)', message: 'По ' + p + ' не оплачено ' + f.unpaid + ' грн (' + f.pct_contract + '% контракту). З’ясуй причину і назви дату оплати. Відповідь до наступної наради.' };
  return { headline: 'ПМу: подати звіт по ' + p, insight: 'За поточний тиждень звіту по ' + p + ' немає', impact: 'Немає даних тижня', message: 'По ' + p + ' немає тижневого звіту. Подай до наступної наради.' };
};

let fb = 0;
const withComment = function (it, fa) {
  const c = fa.facts && fa.facts.comment ? String(fa.facts.comment) : '';
  if (!c || String(it.message).toLowerCase().indexOf(c.toLowerCase()) >= 0) return it;
  return { headline: it.headline, insight: it.insight, impact: it.impact, message: it.message + ' ' + c.charAt(0).toUpperCase() + c.slice(1) + '.' };
};
const money = function (n) { return String(Math.round(Number(n))).replace(/\B(?=(\d{3})+(?!\d))/g, ' '); };
const renderGroup = function (a) {
  const f = a.facts || {}; const its = Array.isArray(f.items) ? f.items : [];
  if (a.kind === 'acts_group') {
    const ls = its.map(function (x) { return '• ' + x.project_id + ' · ' + x.stage + ' · ' + money(x.amount) + ' грн · ' + x.days_over + ' дн.'; });
    return { headline: 'ПМам: прострочені акти — ' + f.count, insight: 'Прострочено актів за графіком: ' + f.count + ' на ' + money(f.total_amount) + ' грн', impact: money(f.total_amount) + ' грн не надійшли; ' + f.comment, message: 'Колеги, до наступної наради по кожному акту: акт подано замовнику — так чи ні; якщо ні — чого бракує і хто відповідає.\n' + ls.join('\n') };
  }
  const ps = its.map(function (x) { return '• ' + x.project_id; });
  return { headline: 'ПМам: здати тижневий звіт — ' + f.count + ' проєктів', insight: 'Немає звіту за тиждень ' + fmtD(f.week_start) + ' по ' + f.count + ' проєктах', impact: 'Немає даних для контролю стану проєктів', message: 'Колеги, до наступної наради здайте тижневий звіт за тиждень ' + fmtD(f.week_start) + ' по проєктах:\n' + ps.join('\n') };
};
const out = actions.map(function (a, i) {
  if (GROUPK[a.kind]) return { a: a, it: renderGroup(a) };
  const fa = itemsFmt[i] || { facts: {} };
  const cand = llmItems.find(function (x) { return x && x.rank === a.rank; });
  if (itemOk(cand, a, fa)) return { a: a, it: withComment({ headline: cand.headline, insight: cand.insight, impact: cand.impact, message: cand.message }, fa) };
  fb += 1;
  return { a: a, it: withComment(fallback(a, fa), fa) };
});

const emoji = function (a) {
  if (a.kind === 'acts_group') return '💰';
  if (a.kind === 'reports_group') return '❓';
  if (a.kind === 'blocker') return '⛔';
  if (a.kind === 'sub_blocked' || (a.advice && (a.advice.purpose === 'act_overdue' || a.advice.purpose === 'blocker_money' || a.advice.purpose === 'client_unpaid'))) return '💰';
  if (a.kind === 'rework') return '🔴';
  if (a.kind === 'etc_red' || a.kind === 'rent_below' || a.kind === 'no_forecast' || (a.advice && a.advice.purpose === 'forecast_missing')) return '🔴';
  if (a.kind === 'no_report') return '❓';
  return '▫️';
};
const DAT = { 'Фіндиректор': 'Фіндиректору', 'ПМ проєкту': 'ПМу проєкту', 'Власник': 'Власнику', 'Відповідальний з наради': 'Відповідальному з наради' };
const actionLine = function (a) {
  const adv = a.advice || {}; const t = adv.action_type; const who = DAT[adv.to_role] || adv.to_role || '';
  if (GROUPK[a.kind]) return '📨 <b>Action:</b> надішліть усім ПМам проєктів (натисніть на текст, щоб скопіювати):';
  if (t === 'call') return '📞 <b>Action:</b> зателефонуйте. Тези (натисніть, щоб скопіювати):';
  if (t === 'propose') return '🧭 <b>Action:</b> надішліть ' + esc(who) + ' — він пропонує варіанти й телефонує вам, ви підтверджуєте або спростовуєте:' + (adv.proposal ? '\nАдресат — пропозиція: підтвердіть або виправте (п. 32).' : '');
  return '📨 <b>Action:</b> надішліть ' + esc(who) + ' (натисніть на текст, щоб скопіювати):';
};
const asOf = brief.data_updated_at ? fmtD(String(brief.data_updated_at).slice(0, 10)) : fmtD(brief.as_of);
const llmErr = ($json && $json.error) ? String($json.error.description || $json.error.message || '').slice(0, 140) : '';
const llmNote = !parsed ? '\n\n⚠️ <b>Тексти за шаблонами:</b> модель недоступна' + (llmErr ? ' (' + esc(llmErr) + ')' : '') : (fb > 0 ? '\n\n⚠️ <b>Тексти за шаблонами:</b> ' + fb + ' з ' + actions.length + ' дій (відповідь моделі не пройшла перевірку)' : '');
const head = 'Станом на ' + asOf + '\n\n📋 <b>Ранковий брифінг · ' + fmtD(brief.as_of) + '</b>' + llmNote + '\n\n<b>План дій на день</b>';
const blocks = out.map(function (o, i) {
  return '\n\n' + emoji(o.a) + ' <b>' + (i + 1) + '. ' + esc(o.it.headline) + '</b>\n• Insight: ' + esc(o.it.insight) + '\n• Impact: ' + esc(o.it.impact) + '\n' + actionLine(o.a) + '\n<pre>' + esc(o.it.message) + '</pre>';
});
const more = [];
let cur = '';
blocks.forEach(function (b) {
  const piece = b.replace(/^\n+/, '');
  if (cur && (cur.length + 2 + piece.length) > 3700) { more.push(cur); cur = piece; } else { cur = cur ? cur + '\n\n' + piece : piece; }
});
if (cur) more.push(cur);
const text = out.length ? head : head + '\n\n• Критичних дій на сьогодні немає';
return { json: { chat_id: src.chat_id, company_id: src.company_id, force: src.force, text: text, more: more, llm_ok: !!parsed, llm_error: llmErr, fallback_items: fb, actions_count: actions.length } };
