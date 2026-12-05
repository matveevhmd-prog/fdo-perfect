// Єдина точка читання даних: шлюз n8n (п. 51) віддає лише JSON за контрактом docs/W6_2_JSON_CONTRACT.md §1.1.
// company_id і role фронтенд не надсилає — шлюз бере їх з user_access за підписаним initData (контракт §1.1).
import { tg } from './theme.js';

let config = null;

export async function loadConfig() {
  if (config) return config;
  try {
    const r = await fetch('config.json', { cache: 'no-store' });
    config = r.ok ? await r.json() : {};
  } catch (e) { config = {}; }
  return config;
}

export function botUsername() { return (config && config.bot_username) || ''; }

export class ApiError extends Error {
  constructor(kind, detail) { super(kind); this.kind = kind; this.detail = detail; }
}

// kind: 'nogateway' | 'network' | 'denied' | 'bad'
export async function getPage(page, projectId) {
  const cfg = await loadConfig();
  if (!cfg.gateway_url) throw new ApiError('nogateway');
  const w = tg();
  const body = { schema: 'miniapp/1', page, initData: (w && w.initData) || '' };
  if (projectId) body.project_id = projectId;
  let res;
  try {
    res = await fetch(cfg.gateway_url, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
  } catch (e) { throw new ApiError('network'); }
  let json;
  try { json = await res.json(); } catch (e) { throw new ApiError('bad'); }
  if (json && json.ok === false) throw new ApiError(json.denied ? 'denied' : 'bad', json.reason || null);
  if (!res.ok || !json || json.ok !== true || typeof json.data !== 'object' || json.data === null) throw new ApiError('bad');
  return json; // конверт: { schema, page, role, company_id, project_id, as_of, ok, data }
}
