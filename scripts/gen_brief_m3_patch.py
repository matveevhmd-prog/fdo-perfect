#!/usr/bin/env python3
"""W15.4 M3: збирає код вузлів Morning Brief з tests/brief_validate/{render,validate}.js і патч update_workflow (JSON).
Запуск: python3 scripts/gen_brief_m3_patch.py  -> workflows/archi_morning_brief_nodes/m3_*.js, m3_patch.json"""
import json, re, pathlib
R = pathlib.Path(__file__).resolve().parent.parent
T = R / 'tests/brief_validate'; O = R / 'workflows/archi_morning_brief_nodes'
def block(f, tag):
    s = (T / f).read_text(); a = s.index('// <%s>' % tag) + len('// <%s>' % tag); b = s.index('// </%s>' % tag)
    return s[a:b].strip('\n')
render, validate = block('render.js', 'render'), block('validate.js', 'validate')
def fn(src, name):  # функція верхнього рівня за назвою (до наступного '\nfunction ' або кінця)
    a = src.index('function %s(' % name); m = re.search(r'\n(?:function |// )', src[a + 5:]); return src[a:a + 5 + m.start()] if m else src[a:]
MAXR = 1  # кількість повторів до моделі після першої спроби [Припущення, п. 55; вартість проти $80, п. 33]
CAR = "chat_id: c.chat_id, company_id: c.company_id, force: c.force, doc: c.doc"
build = "var BR = { MINUS: String.fromCharCode(8722) };\n" + fn(render, 'brD') + "\n" + fn(render, 'buildLlmRequest') + """
var c = $json;
return { json: { chat_id: c.chat_id, company_id: c.company_id, force: c.force, doc: c.doc, body: buildLlmRequest(c.doc), attempt: 0 } };
"""
repair = fn(render, 'buildRepairRequest') + """
var c = $json;
return { json: { chat_id: c.chat_id, company_id: c.company_id, force: c.force, doc: c.doc, body: buildRepairRequest(c.body, c.llm_text, c.errors), attempt: c.attempt + 1 } };
"""
vr = validate + "\n" + render + """
var c = $('Build LLM Request').item.json;
try { var rp = $('Build Repair Request').item.json; if (rp && rp.attempt > c.attempt) c = rp; } catch (e) {}
var doc = c.doc, arr = Array.isArray($json.content) ? $json.content : [];
var llmText = arr.filter(function (x) { return x.type === 'text'; }).map(function (x) { return x.text; }).join('');
var slots = parseLlmSlots(arr) || {};
var dv = validateDoc(doc), sv = validateSlots(doc, slots), errors = dv.concat(sv.errors);
var retry = !sv.ok && c.attempt < %d;
var out = renderBrief(doc, sv.slots);
var llmErr = ($json && $json.error) ? String($json.error.description || $json.error.message || '').slice(0, 140) : '';
return { json: { chat_id: c.chat_id, company_id: c.company_id, force: c.force, doc: doc, body: c.body, attempt: c.attempt, llm_text: llmText, errors: errors, retry: retry,
  text: out.messages[0], more: out.messages.slice(1), fallback_items: out.fallback_items, llm_ok: sv.ok, llm_error: llmErr, doc_errors: dv.length } };
""" % MAXR
files = {'m3_build_llm.js': build, 'm3_repair.js': repair, 'm3_validate_render.js': vr}
for k, v in files.items(): (O / k).write_text(v)
code = lambda n: dict(mode='runOnceForEachItem', language='javaScript', jsCode=files[n])
IFB = lambda l, op: dict(conditions=dict(options=dict(caseSensitive=True, leftValue='', typeValidation='strict', version=2), conditions=[op], combinator='and'), options={})
retry_if = IFB(0, dict(id='retry-1', leftValue='={{ $json.retry }}', rightValue=True, operator=dict(type='boolean', operation='true', singleValue=True)))
alert_if = IFB(0, dict(id='alert-1', leftValue='={{ $json.fallback_items + $json.doc_errors }}', rightValue=0, operator=dict(type='number', operation='gt')))
PG = dict(postgres=dict(id='9RgEysuE2hzWIIQq', name='Postgres account')); TG = dict(telegramApi=dict(id='jDGC5deJSU6Bjk2J', name='Telegram account 4'))
alert_text = "={{ '⚠️ Ранковий брифінг ' + $('Validate And Render').item.json.doc.meta.as_of + ': не пройшли перевірку якості дій — ' + $('Validate And Render').item.json.fallback_items + '; помилок документа — ' + $('Validate And Render').item.json.doc_errors + '. Власнику надіслано шаблонний текст з позначкою. Помилки: ' + JSON.stringify($('Validate And Render').item.json.errors).slice(0, 900) }}"
ops = [
 dict(type='updateNodeParameters', nodeName='Load Brief', replace=True, parameters=dict(resource='database', operation='executeQuery',
   query='SELECT $1::text AS chat_id, $2::text AS company_id, $3::boolean AS force, public.archi_brief_doc($2::uuid) AS doc',
   options={'queryReplacement': '={{ [ String($json.chat_id), String($json.company_id), $json.force === true ] }}'})),
 dict(type='updateNodeParameters', nodeName='Build LLM Request', replace=True, parameters=code('m3_build_llm.js')),
 dict(type='updateNodeParameters', nodeName='Validate And Render', replace=True, parameters=code('m3_validate_render.js')),
 dict(type='removeConnection', source='Validate And Render', target='Add Portfolio Block'),
 dict(type='removeConnection', source='Add Portfolio Block', target='Split Messages'),
 dict(type='removeNode', nodeName='Add Portfolio Block'),
 dict(type='addNode', node=dict(name='Retry?', type='n8n-nodes-base.if', typeVersion=2.2, position=[1344, 96], parameters=retry_if)),
 dict(type='addNode', node=dict(name='Build Repair Request', type='n8n-nodes-base.code', typeVersion=2, position=[1344, -96], parameters=code('m3_repair.js'))),
 dict(type='addNode', node=dict(name='Alert?', type='n8n-nodes-base.if', typeVersion=2.2, position=[1568, 400], parameters=alert_if)),
 dict(type='addNode', node=dict(name='Operator Chat', type='n8n-nodes-base.postgres', typeVersion=2.8, position=[1792, 400], credentials=PG,
   parameters=dict(resource='database', operation='executeQuery', query="SELECT ('' || ua.telegram_user_id) AS chat_id FROM public.user_access ua WHERE ua.role = 'operator' ORDER BY ua.id LIMIT 1"))),
 dict(type='addNode', node=dict(name='Alert Operator', type='n8n-nodes-base.telegram', typeVersion=1.2, position=[2016, 400], credentials=TG,
   parameters=dict(resource='message', operation='sendMessage', chatId='={{ $json.chat_id }}', text=alert_text, additionalFields=dict(appendAttribution=False)))),
 dict(type='addConnection', source='Validate And Render', target='Retry?'),
 dict(type='addConnection', source='Retry?', target='Build Repair Request', sourceIndex=0),
 dict(type='addConnection', source='Build Repair Request', target='Call Anthropic'),
 dict(type='addConnection', source='Retry?', target='Split Messages', sourceIndex=1),
 dict(type='addConnection', source='Retry?', target='Alert?', sourceIndex=1),
 dict(type='addConnection', source='Alert?', target='Operator Chat', sourceIndex=0),
 dict(type='addConnection', source='Operator Chat', target='Alert Operator'),
]
(O / 'm3_patch.json').write_text(json.dumps(ops, ensure_ascii=False))
print({k: len(v) for k, v in files.items()}, len(ops), 'ops')
