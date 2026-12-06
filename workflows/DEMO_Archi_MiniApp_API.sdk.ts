import { workflow, node, trigger, ifElse, expr } from '@n8n/workflow-sdk';

const hook = trigger({
  type: 'n8n-nodes-base.webhook',
  version: 2.1,
  config: {
    name: 'MiniApp API Webhook',
    parameters: { httpMethod: 'POST', path: 'demo-archi-miniapp-api', responseMode: 'responseNode', options: { allowedOrigins: '*' } }
  }
});

const validate = node({
  type: 'n8n-nodes-base.code',
  version: 2,
  config: {
    name: 'Validate InitData',
    parameters: { mode: 'runOnceForAllItems', language: 'javaScript', jsCode: "const crypto = require('crypto');\n// \u041f\u0435\u0440\u0435\u0432\u0456\u0440\u043a\u0430 \u0432\u0445\u043e\u0434\u0443 \u0431\u0435\u0437 \u0442\u043e\u043a\u0435\u043d\u0430: \u043f\u0456\u0434\u043f\u0438\u0441 Telegram (Ed25519, \u043f\u0443\u0431\u043b\u0456\u0447\u043d\u0438\u0439 \u043a\u043b\u044e\u0447 Telegram) + \u043d\u043e\u043c\u0435\u0440 \u0431\u043e\u0442\u0430 (\u043d\u0435 \u0441\u0435\u043a\u0440\u0435\u0442)\nconst BOT_ID = '8813476306';\nconst TG_PUBLIC_KEY_HEX = 'e7bf03a2fa4602af4580703d88dda5bb59f32ed8b02a56c187fe7d34caed242d';\nconst MAX_AGE_SECONDS = 86400;\n// \u0414\u043e\u0441\u0442\u0443\u043f \u0432\u0438\u0437\u043d\u0430\u0447\u0430\u0454 \u0442\u0430\u0431\u043b\u0438\u0446\u044f user_access (\u0440\u0435\u0437\u043e\u043b\u0432\u0435\u0440 \u043a\u043e\u043c\u043f\u0430\u043d\u0456\u0457 \u043f\u0456\u0441\u043b\u044f \u0446\u044c\u043e\u0433\u043e \u0432\u0443\u0437\u043b\u0430)\nconst initData = ($json.body && $json.body.initData) ? $json.body.initData : (($json.query && $json.query.initData) ? $json.query.initData : '');\nif (!initData) { return [{ json: { valid: false, reason: 'no_init_data' } }]; }\nlet signature = null; let authDateStr = null; const kvPairs = [];\nfor (const raw of initData.split('&')) {\n  const idx = raw.indexOf('=');\n  if (idx === -1) continue;\n  const key = raw.substring(0, idx);\n  const rawValue = raw.substring(idx + 1);\n  let value; try { value = decodeURIComponent(rawValue); } catch (e) { value = rawValue; }\n  if (key === 'hash') { continue; }\n  if (key === 'signature') { signature = value; continue; }\n  kvPairs.push(key + '=' + value);\n  if (key === 'auth_date') { authDateStr = value; }\n}\nif (!signature) { return [{ json: { valid: false, reason: 'no_signature' } }]; }\nkvPairs.sort();\nconst NL = String.fromCharCode(10);\nconst dataCheckString = BOT_ID + ':WebAppData' + NL + kvPairs.join(NL);\nlet signatureValid = false;\ntry {\n  const publicKey = crypto.createPublicKey({ key: Buffer.from('302a300506032b6570032100' + TG_PUBLIC_KEY_HEX, 'hex'), format: 'der', type: 'spki' });\n  const sig = Buffer.from(signature.replace(/-/g, '+').replace(/_/g, '/'), 'base64');\n  signatureValid = crypto.verify(null, Buffer.from(dataCheckString), publicKey, sig);\n} catch (e) { signatureValid = false; }\nlet fresh = false; // auth_date \u043e\u0431\u043e\u0432'\u044f\u0437\u043a\u043e\u0432\u0438\u0439: \u0431\u0435\u0437 \u043d\u044c\u043e\u0433\u043e \u0441\u0435\u0441\u0456\u044f \u043d\u0435 \u0441\u0432\u0456\u0436\u0430\nif (authDateStr) { const ageSeconds = (Date.now() / 1000) - parseInt(authDateStr, 10); fresh = ageSeconds >= 0 && ageSeconds < MAX_AGE_SECONDS; }\nlet userId = null;\nfor (const kv of kvPairs) { if (kv.startsWith('user=')) { try { userId = String(JSON.parse(kv.slice(5)).id); } catch (e) {} } }\nconst member = !!userId;\nreturn [{ json: { valid: signatureValid && fresh && member, hashValid: signatureValid, fresh: fresh, member: member, userId: userId } }];" }
  }
});

const isValid = ifElse({
  version: 2.2,
  config: {
    name: 'Is Valid InitData',
    parameters: {
      conditions: {
        options: { caseSensitive: true, typeValidation: 'loose' },
        conditions: [{ leftValue: expr('{{ $json.valid }}'), operator: { type: 'boolean', operation: 'equals' }, rightValue: true }],
        combinator: 'and'
      }
    }
  }
});

const query = node({
  type: 'n8n-nodes-base.postgres',
  version: 2.5,
  config: {
    name: 'Resolve Access And Fetch',
    parameters: {
      operation: 'executeQuery',
      query: "WITH u AS (\n  SELECT CASE WHEN ua.company_id IS NOT NULL THEN ua.company_id\n              WHEN ua.role = 'operator' THEN (SELECT c.company_id FROM public.companies c ORDER BY c.created_at LIMIT 1) END AS cid,\n         ua.role AS role\n  FROM public.user_access ua\n  WHERE ua.telegram_user_id = NULLIF($1::text, '')::bigint\n  ORDER BY (ua.company_id IS NULL) LIMIT 1\n), r AS (\n  SELECT u.cid, u.role, $2::text AS pg, NULLIF($3::text, '') AS pid FROM (SELECT 1) x LEFT JOIN u ON true\n), d AS (\n  SELECT r.*,\n    CASE\n      WHEN r.cid IS NULL THEN jsonb_build_object('ok', false, 'denied', true, 'reason', 'access')\n      WHEN r.pg = 'portfolio' THEN public.miniapp_portfolio(r.cid, r.role, NULL)\n      WHEN r.pg = 'project' AND r.pid IS NOT NULL THEN public.miniapp_project(r.cid, r.pid, r.role, NULL)\n      WHEN r.pg = 'evm' AND r.pid IS NOT NULL THEN public.miniapp_evm(r.cid, r.pid, r.role)\n      WHEN r.pg = 'evm_portfolio' THEN public.miniapp_evm_portfolio(r.cid, r.role)\n      WHEN r.pg = 'koshtorys' AND r.pid IS NOT NULL THEN\n        CASE WHEN r.role IN ('owner','operator','pm') THEN public.koshtorys_tab_data(r.cid, r.pid, r.role)\n             WHEN r.role = 'executor' THEN public.koshtorys_tab_data_exec(r.cid, r.pid)\n             ELSE jsonb_build_object('ok', false, 'denied', true, 'reason', 'role') END\n      WHEN r.pg = 'brief' THEN\n        CASE WHEN r.role IN ('owner','operator') THEN public.archi_brief_doc(r.cid, NULL)\n             ELSE jsonb_build_object('ok', false, 'denied', true, 'reason', 'role') END\n      ELSE jsonb_build_object('ok', false, 'reason', 'bad_request')\n    END AS x\n  FROM r\n)\nSELECT CASE\n  WHEN jsonb_exists(d.x, 'schema') OR (jsonb_exists(d.x, 'ok') AND (d.x->>'ok') = 'false') THEN d.x\n  WHEN d.pg = 'koshtorys' THEN jsonb_build_object('schema','miniapp/1','page','koshtorys','role',d.role,'company_id',d.cid,'project_id',d.pid,'as_of',(d.x->>'data_updated_at')::timestamptz::date,'ok',true,'data',d.x)\n  WHEN d.pg = 'brief' THEN jsonb_build_object('schema','miniapp/1','page','brief','role',d.role,'company_id',d.cid,'project_id',NULL,'as_of',d.x#>>'{meta,data_date}','ok',true,'data',d.x)\n  ELSE d.x END AS body\nFROM d;",
      options: { queryReplacement: expr('{{ [ String($("Validate InitData").first().json.userId ?? ""), String($("MiniApp API Webhook").first().json.body?.page ?? ""), String($("MiniApp API Webhook").first().json.body?.project_id ?? "") ] }}') }
    },
    credentials: { postgres: { id: '9RgEysuE2hzWIIQq', name: 'Postgres account' } }
  }
});

const respondOk = node({
  type: 'n8n-nodes-base.respondToWebhook',
  version: 1.4,
  config: {
    name: 'Respond JSON',
    parameters: { respondWith: 'json', responseBody: expr('{{ $json.body }}'), options: { responseCode: 200 } }
  }
});

const respondDenied = node({
  type: 'n8n-nodes-base.respondToWebhook',
  version: 1.4,
  config: {
    name: 'Respond Unauthorized',
    parameters: { respondWith: 'json', responseBody: expr('{{ { ok: false, denied: true, reason: "initData" } }}'), options: { responseCode: 401 } }
  }
});

export default workflow('demo-archi-miniapp-api', 'DEMO Archi MiniApp API')
  .add(hook)
  .to(validate)
  .to(isValid.onTrue(query.to(respondOk)).onFalse(respondDenied));
