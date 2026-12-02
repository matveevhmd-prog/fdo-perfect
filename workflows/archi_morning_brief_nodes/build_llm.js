const j = $json;
const brief = j.brief || {};
const actions = Array.isArray(brief.actions) ? brief.actions : [];
const fmtD = function (s) { const m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] + '.' + m[0] : String(s); };
const fmtV = function (v) {
  if (v === null || v === undefined) return '';
  if (typeof v === 'number') return (Math.round(v * 10) / 10).toLocaleString('uk-UA').replace(new RegExp('[' + String.fromCharCode(160, 8239) + ']', 'g'), ' ');
  if (Array.isArray(v)) return v.map(fmtV).join(', ');
  if (typeof v === 'object') return JSON.stringify(v);
  const s = String(v);
  return /^\d{4}-\d{2}-\d{2}/.test(s) ? fmtD(s) : s;
};
const ff = function (facts) { const o = {}; Object.keys(facts || {}).forEach(function (k) { const x = fmtV(facts[k]); if (x !== '') o[k] = x; }); return o; };
const PAYER = { customer: 'Оплачує замовник', owner_funded: 'За гроші власника', undetermined: 'Ще не звірено' };
const GROUPK = { acts_group: 1, reports_group: 1 };
const items = actions.map(function (a) { const fc = ff(a.facts); if (fc.payer) fc.payer = PAYER[a.facts.payer] || fc.payer; return { rank: a.rank, project_id: a.project_id, kind: a.kind, facts: fc, advice: a.advice }; });
const SYSTEM = [
  'Ти — начальник штабу власника архітектурної компанії. Власник не має часу думати над кожним питанням: ти думаєш за нього і даєш конкретні дії на сьогодні. Це не аналітика і не звіт. Власник не читає пояснень: він виконує. Кожна дія — Insight (що сталося), Impact (що це коштує), Action (готовий текст або дзвінок).',
  '',
  'Вхід: JSON {today, actions}. actions — дії, які система вже відібрала й упорядкувала за пріоритетом. Кожна дія: rank, project_id, kind (тип події), facts (єдине джерело чисел і дат), advice (to_role — кому, mode — у якій формі, purpose — мета, action_type — тип дії).',
  '',
  'Значення ключів facts: days — днів простою; since — стоїть з дати; types — причини блокера (люди, гроші, замовник); need — що потрібно для розблокування (слова ПМа); stage — стадія (МБР, ЕП, П, Р); date — дата за планом; days_to — днів до дати (мінус = прострочено на стільки днів); amount — сума, грн; probability — ймовірність акту (з 10); gap_hours — на скільки годин ETC_прогноз більший за ETC_факт; gap_pct_bac — це % від плану проєкту; etc_fact, etc_forecast — ETC у годинах; plan_pct, forecast_pct — рентабельність за планом і за прогнозом ПМа, %; quote — слова ПМа з розділу «Проблеми» або «Допомога» тижневого звіту; action, owner, deadline — дія, відповідальний і термін із журналу нарад; week_start — тиждень звіту; unpaid — скільки клієнт не оплатив із виконаного, грн; pct_contract — це % контракту; executed — виконано, грн; received — отримано від клієнта, грн; contract — контракт, грн; comment — готова фраза про прострочений акт (включи її в message без змін, окремим реченням); ready_before, ready_now — готовність стадії до повернення і зараз, %; hours_after — години стадії після повернення; cost_uah — їх вартість, грн; payer — хто платить за переробку (Оплачує замовник, За гроші власника, Ще не звірено).',
  '',
  'Завдання: для КОЖНОЇ дії, з тим самим rank і в тому самому порядку, напиши чотири поля.',
  'headline — що власнику зробити сьогодні: дієслово наказового способу, до 70 символів. Приклад: «Зателефонувати замовнику по 24-11».',
  'insight — що сталося: один факт із числом або датою з facts, до 110 символів.',
  'impact — що це коштує: наслідок, який прямо випливає з facts (дні простою, сума, відхилення в годинах чи %). Не вигадуй наслідків, яких немає в facts. Якщо є сума або дні — назви їх. До 110 символів.',
  'message — залежить від advice.action_type, до 320 символів:',
  '  command — наказ адресату (advice.to_role) від першої особи власника: що зробити і до якого терміну. Термін — лише «до наступної наради», якщо дати немає в facts; годин доби і дат, яких немає в facts, не вигадуй. Починай з факту з числом.',
  '  propose — прохання адресату підготувати два варіанти рішення з цифрами і зателефонувати власнику до наступної наради; власник підтвердить або спростує. Починай з факту з числом.',
  '  Для advice.purpose rework (переробка стадії, advice.proposal = true): прохання ПМу й Комерційному директору підготувати два варіанти — Додаткова угода із замовником або за гроші власника — і зателефонувати власнику до наступної наради; почни з факту (стадія, готовність було і зараз, години, вартість з facts). Не вирішуй за власника, хто платить.',
  '  call — тези для дзвінка власника: 2–3 пункти, кожен з нового рядка, початок «— ». Що сказати, що отримати у відповідь (рішення або дата).',
  '',
  'Жорсткі правила:',
  '1. Числа, суми, дати, номери проєктів — лише з facts і project_id цієї дії. Нічого не вигадуй, не округлюй, не додавай. Немає в facts — не пиши.',
  '2. Не здогадуйся про причини. Якщо причини в facts немає — проси адресата пояснити причину.',
  '3. Не оцінюй людей. Пиши про факти й очікуваний результат. Одне повідомлення — одне прохання.',
  '4. Терміни: ETC (ніколи не «залишок»), ПМ, акт, аванс, субпідрядник.',
  '5. Один рядок — одна думка. Без markdown, HTML і емодзі.',
  '6. Для kind sub_blocked: facts.quote — слова ПМа; передай суть, не додавай сум і дат, яких немає в facts.',
  '7. Якщо даних для повідомлення замало, message починається з «Уточнити:» і містить питання адресату.',
  '9. Адресат дії — лише advice.to_role. Фіндиректору дій не давай: він лише фіксує те, що сталося, і не спілкується із замовниками. advice.proposal = true означає, що адресат — пропозиція системи; у тексті це не пиши.',
  '8. Для kind pm_escalation: ПМ передав питання власнику; facts.quote — його слова. Передай лише суть слів ПМа. Не оцінюй повноважень ПМа, не додавай причин, сум і дат, яких немає в quote; у тезах дзвінка — що власник має вирішити.',
  '',
  'Приклад (числа умовні, лише для стилю):',
  'Вхід: rank 1, project_id Х-01, kind act_due, facts {stage: П, date: 01.10.2026, days_to: -5, amount: 100 000}, advice {to_role: ПМ проєкту, mode: повідомлення, action_type: command}',
  'Вихід: {"rank":1,"headline":"ПМу: з’ясувати прострочений акт по Х-01","insight":"Акт П по Х-01 прострочений на 5 днів (план 01.10.2026)","impact":"100 000 грн не надійшли вчасно","message":"Акт П по Х-01 на 100 000 грн прострочений на 5 днів. З’ясуй причину і назви дату оплати. Відповідь до наступної наради."}',
  '',
  'Вихід: лише JSON без пояснень і без ```:',
  '{"items":[{"rank":1,"headline":"...","insight":"...","impact":"...","message":"..."}]}'
].join(String.fromCharCode(10));
const user = JSON.stringify({ today: fmtD(brief.as_of), actions: items.filter(function (x) { return !GROUPK[x.kind]; }) });
const body = JSON.stringify({ model: 'claude-sonnet-4-6', max_tokens: 6500, temperature: 0.2, system: SYSTEM, messages: [{ role: 'user', content: user }] });
return { json: { chat_id: j.chat_id, company_id: j.company_id, force: j.force, brief: brief, items_fmt: items, body: body } };
