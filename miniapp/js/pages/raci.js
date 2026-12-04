import { h } from '../dom.js';
import { D } from '../dict.js';
import { isoDate } from '../fmt.js';
import { pageHead, section, stateBox } from '../ui.js';

const R = D.raci;

export function renderRaci(env) {
  const d = env.data;
  const raci = d.raci || d;
  const out = [pageHead(`${R.title} ${env.project_id || ''}`.trim(), null)];
  const sub = h('div', { class: 'subhead' },
    [raci.version_date ? `${R.version} ${isoDate(raci.version_date)}` : null, raci.status === 'demo' ? R.demo : null].filter(Boolean).join(' · '));
  out.splice(1, 0, sub);
  if (!Array.isArray(raci.roles) || !raci.roles.length) { out.push(stateBox(R.empty)); return out; }

  out.push(section(R.roles, null,
    h('div', { class: 'pills' }, raci.roles.map((r) => h('span', { class: 'pill' }, r))),
    h('div', { class: 'note' }, R.inherited)));
  out.push(section(R.howTo, null, R.order.map((k) => h('div', { class: 'raci-line' }, h('b', null, k), h('span', null, R.legend[k])))));
  out.push(section(null, null, (raci.matrix || []).map((m) => h('div', { class: 'raci-row' },
    h('div', { class: 'act-name' }, m.activity),
    R.order.filter((k) => (m[k] || []).length).map((k) => h('div', { class: 'raci-line' }, h('b', null, k), h('span', null, m[k].join(', '))))))));
  return out;
}
