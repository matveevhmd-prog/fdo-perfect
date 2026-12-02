const j = $json;
const brief = j.brief || {};
const fmtD = function (s) { const m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] + '.' + m[0] : String(s); };
const MINUS = String.fromCharCode(8722);
const sp = function (n) { return String(Math.abs(Math.round(Number(n)))).replace(/\B(?=(\d{3})+(?!\d))/g, ' '); };
const money = function (n) { return (Number(n) < 0 ? MINUS : '') + sp(n); };
const num1 = function (v) { return String(Math.round(Number(v) * 10) / 10).replace('.', ','); };
const PAYER = { customer: 'Оплачує замовник', owner_funded: 'За гроші власника', undetermined: 'Ще не звірено' };
const bp = {}; (Array.isArray(brief.by_project) ? brief.by_project : []).forEach(function (p) { bp[p.project_id] = p; });
const rw = {}; (Array.isArray(brief.rework) ? brief.rework : []).forEach(function (r) { rw[r.project_id] = r; });
const p10 = brief.p10 || {};
const dev = Array.isArray(brief.deviations) ? brief.deviations : [];
const evOf = function (pid) { const o = {}; ((bp[pid] || {}).events || []).forEach(function (e) { if (!o[e.kind]) o[e.kind] = e; }); return o; };
const PRI = ['rework', 'burn', 'blocker', 'sub_blocked', 'pm_escalation', 'client_unpaid', 'etc_red', 'rent_below', 'doc_deadline', 'forecast_missing'];
const LIMIT = 5;
const stories = [];
const inStory = {};
dev.forEach(function (d) {
  if (stories.length >= LIMIT || d.group !== 'deviation' || !(Number(d.profit_diff) < 0)) return;
  const ev = evOf(d.project_id);
  const pr = p10[d.project_id] || null;
  if (pr && Number(pr.idx) < 1 && Number(pr.hours) > 0 && Number(pr.owner_money_uah) > 0) ev.burn = { kind: 'burn', facts: pr, advices: [{ purpose: 'burn', to_role: 'ПМ проєкту', action_type: 'propose', proposal: true }] };
  if (rw[d.project_id]) ev.rework = { kind: 'rework', facts: rw[d.project_id], advices: ((ev.rework || {}).advices) || [{ purpose: 'rework', to_role: 'ПМ проєкту', action_type: 'propose', proposal: true }] };
  const prim = PRI.filter(function (k) { return ev[k]; })[0];
  if (!prim) return;
  const pe = ev[prim];
  const adv = (pe.advices && pe.advices[0]) || pe.advice || {};
  const row = {}; (d.rows || []).forEach(function (r) { row[r.id] = r; });
  const s3 = row['S-03'] || {};
  const act = ev.act_due ? ev.act_due.facts : null;
  inStory[d.project_id] = 1;
  const f = pe.facts || {};
  const fmtF = { project_id: d.project_id, kind: prim };
  Object.keys(f).forEach(function (k) { const v = f[k]; if (v === null || v === undefined) return; fmtF[k] = (typeof v === 'string' && /^\d{4}-\d{2}-\d{2}/.test(v)) ? fmtD(v) : (typeof v === 'number' ? num1(v) : (Array.isArray(v) ? v.join(', ') : v)); });
  if (prim === 'burn') { fmtF.week_start = fmtD(f.week_start); fmtF.prev_week = fmtD(f.prev_week); }
  if (prim === 'rework') fmtF.payer = PAYER[f.payer] || PAYER.undetermined;
  fmtF.profit_diff = money(s3.diff); fmtF.profit_plan = money(s3.plan); fmtF.profit_forecast = money(s3.forecast);
  stories.push({ rank: stories.length + 1, project_id: d.project_id, kind: 'story', primary: prim, facts_raw: f, facts: fmtF, advice: adv, s3: s3, act: act, ev_quote: (ev.pm_escalation || ev.sub_blocked || {}).facts || null, unpaid: ev.client_unpaid ? ev.client_unpaid.facts : null, p10: pr, rework: rw[d.project_id] || null, overdue_days: d.overdue_days, overdue_acts: d.overdue_acts });
});
const waiting = [];
(Array.isArray(brief.by_project) ? brief.by_project : []).forEach(function (p) {
  if (inStory[p.project_id]) return;
  const e = ((p.events || []).filter(function (x) { return x.kind === 'pm_escalation'; })[0]);
  if (e) waiting.push({ project_id: p.project_id, quote: e.facts.quote, week_start: e.facts.week_start });
});
const other = [];
(Array.isArray(brief.by_project) ? brief.by_project : []).forEach(function (p) {
  if (inStory[p.project_id]) return;
  const e = ((p.events || []).filter(function (x) { return x.kind === 'sub_blocked'; })[0]);
  if (e) other.push({ project_id: p.project_id, quote: e.facts.quote, week_start: e.facts.week_start, to_role: (e.advices && e.advices[0] && e.advices[0].to_role) || 'ПМ проєкту' });
});
const groups = (Array.isArray(brief.actions) ? brief.actions : []).filter(function (a) { return a.kind === 'acts_group' || a.kind === 'reports_group'; });
const SYSTEM = [
  'Ти — начальник штабу власника архітектурної компанії. Власник не читає пояснень, він виконує. Ти пишеш лише текст повідомлення (message), яке власник скопіює й надішле адресату, або тези дзвінка.',
  '',
  'Вхід: JSON {today, items}. Кожен item: rank, project_id, primary (головна причина), facts (єдине джерело чисел і дат; значення вже відформатовані), advice (to_role — кому, action_type — тип дії).',
  '',
  'Завдання: для КОЖНОГО item, з тим самим rank, напиши message, до 320 символів:',
  '  command — наказ адресату (advice.to_role) від першої особи власника: що зробити до наступної наради.',
  '  propose — прохання адресату підготувати два варіанти рішення з цифрами і зателефонувати власнику до наступної наради; власник підтвердить або спростує.',
  '  call — тези дзвінка власника: 2–3 пункти, кожен з нового рядка, початок «— ». Що сказати, що отримати у відповідь (рішення або дата).',
  '  primary rework: прохання ПМу й Комерційному директору підготувати два варіанти — Додаткова угода із замовником або за гроші власника. Не вирішуй за власника, хто платить.',
  '  primary burn: команда за період між звітами витратила стільки годин, а готовність зросла на стільки п.п.; прохання з’ясувати, що з цього було за ТЗ, а що ні, і підготувати варіанти.',
  '',
  'Жорсткі правила:',
  '1. Числа, суми, дати, номери проєктів — лише з facts і project_id цього item. Не обчислюй нових чисел (різниць, відсотків, пунктів): якщо числа немає у facts — не пиши його.',
  '2. Не здогадуйся про причини. Не оцінюй людей.',
  '3. Терміни: ETC (ніколи не «залишок»), ПМ, акт, аванс, субпідрядник. Фіндиректору дій не давай.',
  '4. Без markdown, HTML, емодзі і посилань на пункти документів. Не вказуй годин доби й дат, яких немає в facts: термін — «до наступної наради».',
  '5. Якщо даних замало, message починається з «Уточнити:» і містить питання адресату.',
  '',
  'Вихід: лише JSON без пояснень і без ```:',
  '{"items":[{"rank":1,"message":"..."}]}'
].join(String.fromCharCode(10));
const user = JSON.stringify({ today: fmtD(brief.as_of), items: stories.map(function (s) { return { rank: s.rank, project_id: s.project_id, primary: s.primary, facts: s.facts, advice: { to_role: s.advice.to_role, action_type: s.advice.action_type } }; }) });
const body = JSON.stringify({ model: 'claude-sonnet-4-6', max_tokens: 3000, temperature: 0.2, system: SYSTEM, messages: [{ role: 'user', content: user }] });
return { json: { chat_id: j.chat_id, company_id: j.company_id, force: j.force, brief: brief, stories: stories, waiting: waiting, other: other, groups: groups, body: body } };
