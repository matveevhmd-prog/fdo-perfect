import { h } from '../dom.js';
import { D } from '../dict.js';
import { num, unitValue, toneClass, dateTime, isoDate } from '../fmt.js';
import { pageHead, section, kv, table, linkRow, externalLink, stateBox } from '../ui.js';

const K = D.kosh;
const money = (v) => num(v, { min: 2, max: 2 }); // макет: суми Кошториса з копійками

export function renderKoshtorys(env, { navigate }) {
  const d = env.data;
  const out = [pageHead(`${K.title} ${env.project_id || d.project_id || ''}`.trim(), env.as_of, D.stateAsOf)];
  if (d.has_version === false) { out.push(stateBox(K.noVersion)); return out; }
  const owner = env.role !== 'executor';
  const t = d.totals || {};

  const top = [];
  if (t.contract !== undefined) top.push(h('div', { class: 'kv stack' }, h('span', { class: 'k' }, K.contract), h('span', { class: 'v big' }, `${num(t.contract)} грн`)));
  if (t.rent_contract_pct !== undefined) top.push(kv(K.rentContract, unitValue(t.rent_contract_pct, 'pct')));
  if (owner) {
    if (t.cost_team !== undefined) top.push(kv(K.team, money(t.cost_team)));
    if (t.cost_sub !== undefined) top.push(kv(K.sub, money(t.cost_sub)));
    if (t.cost !== undefined) top.push(kv(K.cost, money(t.cost)));
    if (t.profit !== undefined) top.push(kv(K.profit, money(t.profit)));
  }
  if (t.rent_cost_pct !== undefined) top.push(kv(K.rentCost, unitValue(t.rent_cost_pct, 'pct')));
  if (t.hours !== undefined) top.push(kv(K.hoursPlan, `${num(t.hours)} ${K.hoursUnit}`));
  if (d.version && d.version.version_no !== undefined && !owner) { /* версія виконавцю — у блоці «Версії» */ }
  out.push(section(null, null, ...top));

  if (d.kind === 'visit' && d.visit) {
    const v = d.visit;
    const kids = [kv(K.visits, num(v.visits)), kv(K.visitHours, `${num(v.hours)} ${K.hoursUnit}`)];
    if (v.price !== undefined) kids.push(kv(K.visitPrice, `${num(v.price)} грн`));
    if (v.rate !== undefined) kids.push(kv(K.visitRate, `${num(v.rate)} грн`));
    out.push(section(K.title, null, ...kids));
  }

  if (Array.isArray(d.stages) && d.stages.length) {
    if (owner) {
      out.push(section(K.stages, K.stageProfit, d.stages.map((s) => {
        const hasProfit = s.profit !== null && s.profit !== undefined;
        return h('div', { class: 'item' },
          h('div', { class: 'kv plain' },
            h('span', null, s.stage),
            h('span', { class: 'v ' + (hasProfit ? toneClass(s.profit < 0 ? 'red' : 'green') : 'mut') },
              hasProfit ? `${money(s.profit)}${s.rent_pct !== null && s.rent_pct !== undefined ? '  ' + unitValue(s.rent_pct, 'pct') : ''}` : '—')),
          h('div', { class: 'note tight' },
            [s.price !== null && s.price !== undefined ? `${K.price} ${num(s.price)}` : null,
              s.cost !== null && s.cost !== undefined ? `${K.costWord} ${num(s.cost, { min: 2, max: 2 })}` : null,
              `${num(s.hours)} ${K.hoursUnit}`].filter(Boolean).join(' · ')));
      })));
    } else {
      out.push(section(K.stages, K.stageHours, d.stages.map((s) => kv(s.stage, `${num(s.hours)} ${K.hoursUnit}`))));
    }
  }

  if (Array.isArray(d.versions) && d.versions.length) {
    const cur = d.version ? d.version.version_no : null;
    out.push(section(K.versions, null, d.versions.map((v) => {
      const status = v.version_no === cur && v.status === 'approved' ? K.versionStatus.approved : (K.versionStatus[v.status] || v.status || '');
      const note = v.delta ? String(v.delta) : (v.version_no === minVersion(d.versions) ? K.firstVersion : K.noDelta);
      return h('div', { class: 'item' },
        h('div', { class: 'kv plain' },
          h('span', null, `v${v.version_no} · ${dateTime(v.created_at || v.approved_at)}`),
          h('span', { class: 'v ' + (v.version_no === cur ? 't-green' : 'mut') }, status)),
        h('div', { class: 'note tight' }, note));
    })));
  }

  const ch = Array.isArray(d.changes) ? d.changes : [];
  out.push(section(K.changes, null, ch.length
    ? ch.map((c) => h('div', { class: 'item' },
      h('div', { class: 'kv plain' }, h('span', null, K.reason[c.reason] || c.reason || ''), c.funding ? h('span', { class: 'v' }, K.funding[c.funding] || c.funding) : null),
      h('div', { class: 'note tight' }, [c.delta_hours !== undefined && c.delta_hours !== null ? `${unitValue(c.delta_hours, 'hours', { sign: true })} ${K.hoursUnit}` : null, c.approved_at ? isoDate(c.approved_at) : null].filter(Boolean).join(' · '))))
    : h('div', { class: 'note flush' }, K.none)));

  const links = [];
  const docs = d.documents || {};
  const curV = (d.versions || []).find((v) => v.version_no === (d.version || {}).version_no);
  const fileUrl = (curV && curV.file_url) || (docs.koshtorys_spreadsheet_id ? `https://docs.google.com/spreadsheets/d/${encodeURIComponent(docs.koshtorys_spreadsheet_id)}` : null);
  if (owner) {
    links.push(externalLink(K.fileLink, fileUrl));
    links.push(externalLink(K.contractLink, docs.contract_url));
  }
  links.push(linkRow(K.raciLink, null, () => navigate(`#/raci/${encodeURIComponent(env.project_id || d.project_id)}`)));
  out.push(h('section', { class: 'card-row' }, links));
  return out;
}

function minVersion(vs) { return vs.reduce((m, v) => Math.min(m, v.version_no), Infinity); }
