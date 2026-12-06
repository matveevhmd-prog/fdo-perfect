import { h, clear } from '../dom.js';
import { D } from '../dict.js';
import { num, isoDate } from '../fmt.js';
import { pageHead, section, stateBox } from '../ui.js';
import { getPage, ApiError } from '../api.js';

// «EVM (класичний)» — окрема гілка (п. 8, 13, 14): лише класичні назви, колір за порогами не застосовується (D8).
// Усі числа приходять із SQL (`miniapp_evm`, `miniapp_evm_portfolio`); фронтенд лише відображає. Ключ, якого немає у відповіді
// (виконавець, п. 39), не друкується — ролі фронтенд не перевіряє.
const E = D.evm;

const idx = (v) => num(v, { min: 3, max: 3 });
const money = (v) => (v === null || v === undefined ? '—' : `${num(v)} ${E.unitMoney}`);

function statusLine(d, asOf) {
  const parts = [`${D.stateAsOf} ${isoDate(d.as_of_status)}`];
  if (asOf) parts.push(`${D.appAsOf} ${isoDate(asOf)}`);
  return h('p', { class: 'evm-asof' }, parts.join(' · '));
}

function indexTiles(values) {
  return h('div', { class: 'evm-idx' }, ['cpi', 'spi'].map((k) =>
    h('div', null, h('div', { class: 'k' }, E.names[k]), h('div', { class: 'v' }, idx(values[k])))));
}

function valueRows(values) {
  const has = (k) => Object.prototype.hasOwnProperty.call(values, k);
  const row = (k) => h('div', { class: 'kv evm-kv' }, h('span', { class: 'k' }, E.names[k]),
    h('span', { class: 'v' }, k === 'tcpi' ? idx(values[k]) : money(values[k])));
  const rows = [];
  // Групи показуються лише з ключами, які прийшли зі шлюзу; виконавець (лише TCPI) бачить рядок без заголовка групи.
  const moneyKeys = E.order.filter((k) => k !== 'tcpi' && has(k));
  E.groups.forEach(([title, keys]) => {
    const present = keys.filter(has);
    if (!present.length) return;
    if (moneyKeys.length) rows.push(h('div', { class: 'evm-grp' }, title));
    present.forEach((k) => rows.push(row(k)));
  });
  return rows;
}

function notesBlock(notes) {
  return (notes || []).map((n) => h('div', { class: 'note' }, `${E.names[String(n.k).toLowerCase()] || n.k}: ${n.text}`));
}

function emptyBlock(d) {
  return h('div', { class: 'evm-empty' }, h('strong', null, d.note || E.baselineMissing), h('div', null, E.noPlanHint));
}

// Розділ у картці проєкту (після «Блокер і ймовірність документації», перед RACI).
export function evmBody(env) {
  const d = env.data;
  if (!d.has_baseline) return [statusLine(d, env.as_of), emptyBlock(d)];
  const out = [statusLine(d, env.as_of), indexTiles(d.values || {}), ...valueRows(d.values || {}), ...notesBlock(d.notes)];
  const src = [E.sources[d.source] || d.source, d.packages !== undefined && d.packages !== null ? `${num(d.packages)} ${E.packagesWord}` : null,
    d.baseline_no !== undefined && d.baseline_no !== null ? `${E.baselineWord} ${num(d.baseline_no)}` : null].filter(Boolean);
  if (src.length) out.push(h('div', { class: 'evm-src' }, src.join(' · ')));
  return out;
}

// Слот у картці: другий запит до шлюзу (page: evm); недоступний договір АН і відмова ролі — розділ не показується.
export function evmSlot(projectId) {
  const slot = h('div', { class: 'evm-slot' });
  if (!projectId) return slot;
  getPage('evm', projectId).then((env) => {
    clear(slot);
    slot.appendChild(section(E.title, null, ...evmBody(env)));
  }).catch((e) => {
    if (e instanceof ApiError && (e.kind === 'denied' || e.kind === 'nogateway')) return;
    clear(slot);
    slot.appendChild(section(E.title, null, h('div', { class: 'note' }, D.loadFail)));
  });
  return slot;
}

// Сторінка портфеля (`#/evm`, page: evm_portfolio).
export function renderEvmPortfolio(env, { navigate }) {
  const d = env.data;
  const out = [pageHead(`${E.title}`, env.as_of)];
  const body = [h('p', { class: 'evm-asof' }, `${E.portfolioHead} · ${D.stateAsOf} ${isoDate(d.as_of_status)}`)];
  if (!d.has_baseline) {
    body.push(emptyBlock(d));
  } else {
    body.push(indexTiles(d.values || {}), ...valueRows(d.values || {}), ...notesBlock(d.notes));
    body.push(h('div', { class: 'evm-src' }, `${E.counted} ${num(d.projects_counted)} ${E.of} ${num(d.projects_total)} ${E.projectsWord}`));
  }
  out.push(section(null, null, ...body));
  if (d.has_baseline && Array.isArray(d.projects) && d.projects.length) out.push(projectList(d, navigate));
  return out;
}

function projectList(d, navigate) {
  const withVac = d.projects.some((p) => Object.prototype.hasOwnProperty.call(p, 'vac'));
  const cols = withVac ? E.cols : E.cols.slice(0, -1);
  const grid = withVac ? 'gevm4' : 'gevm3';
  const rows = d.projects.map((p) => {
    const go = () => navigate(`#/project/${encodeURIComponent(p.id)}`);
    if (!p.has_baseline) {
      return h('button', { class: 'grid row ' + grid + ' full', type: 'button', onclick: go },
        h('span', { class: 'lbl' }, p.id), h('span', { class: 'r mut evm-nobase' }, E.baselineMissing));
    }
    return h('button', { class: 'grid row ' + grid + ' full', type: 'button', onclick: go },
      h('span', { class: 'lbl' }, p.id), h('span', { class: 'r' }, idx(p.cpi)), h('span', { class: 'r' }, idx(p.spi)),
      withVac ? h('span', { class: 'r' }, num(p.vac)) : null);
  });
  return section(`${D.portfolio.projectsTitle} · ${num(d.projects_total)}`, null,
    h('div', { class: 'grid hd ' + grid }, cols.map((c, i) => h('span', { class: i ? 'r' : '' }, c))), ...rows);
}
