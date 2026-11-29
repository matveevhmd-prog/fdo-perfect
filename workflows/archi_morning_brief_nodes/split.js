const out = [];
$input.all().forEach(function (it, idx) {
  const j = it.json;
  const parts = [String(j.text || '')].concat(Array.isArray(j.more) ? j.more : []);
  parts.forEach(function (t, k) {
    out.push({ json: { chat_id: j.chat_id, company_id: j.company_id, force: j.force, text: t, part: k + 1, parts: parts.length, llm_ok: j.llm_ok, fallback_items: j.fallback_items }, pairedItem: { item: idx } });
  });
});
return out;
