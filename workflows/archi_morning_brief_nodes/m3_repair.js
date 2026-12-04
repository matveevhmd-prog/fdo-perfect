function buildRepairRequest(prevBody, llmText, errors) {
  var b = JSON.parse(prevBody);
  b.messages = b.messages.concat([{ role: 'assistant', content: String(llmText) }, { role: 'user', content: 'Перевірка не пройшла. Виправ лише зазначені слоти й поверни той самий JSON повністю. Помилки: ' + JSON.stringify(errors.map(function (e) { return { id: e.slot, msg: e.msg }; })) }]);
  return JSON.stringify(b);
}
var c = $json;
return { json: { chat_id: c.chat_id, company_id: c.company_id, force: c.force, doc: c.doc, body: buildRepairRequest(c.body, c.llm_text, c.errors), attempt: c.attempt + 1 } };
