var BR = { MINUS: String.fromCharCode(8722) };
function brD(s) { var m = String(s).slice(0, 10).split('-'); return m.length === 3 ? m[2] + '.' + m[1] + '.' + m[0] : String(s); }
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
var c = $json;
return { json: { chat_id: c.chat_id, company_id: c.company_id, force: c.force, doc: c.doc, body: buildLlmRequest(c.doc), attempt: 0 } };
