import { h } from './dom.js';
import { icon, SIZE } from './icons.js';
import { D } from './dict.js';
import { num, unitValue, toneClass, isoDate } from './fmt.js';

export function pageHead(title, asOf, prefix = D.appAsOf) {
  return h('header', { class: 'head' },
    asOf ? h('div', { class: 'asof' }, `${prefix} ${isoDate(asOf)}`) : null,
    h('h1', null, title));
}

export function section(title, sub, ...kids) {
  return h('section', { class: 'sec' },
    title ? h('h2', null, title) : null,
    sub ? h('div', { class: 'sub' }, sub) : null,
    ...kids);
}

export function foot(lines) {
  return h('div', { class: 'foot' }, lines.map((l) => h('span', null, l)));
}


// Клітинка контракту §1.2: значення й тон приходять зі шлюзу, фронтенд їх не рахує.
export function cellSpans(cell, { scale = null, signDiff = true } = {}) {
  const c = cell || {};
  const t = c.tone || {};
  // Рентабельність (pct): значення з одним знаком після коми, різниця — у п.п. (дошки Main.dc.html, Project.dc.html)
  const val = (k, sign) => (c.unit === 'pct'
    ? (k === 'diff' ? unitValue(c[k], 'pp', { sign }) : (c[k] === null || c[k] === undefined ? '—' : num(c[k], { min: 1, max: 1, sign }) + '%'))
    : unitValue(c[k], c.unit, { sign, scale }));
  const mk = (k, sign) => h('span', { class: 'r ' + toneClass(t[k]) }, val(k, sign));
  return [mk('plan', false), mk('fact', false), mk('forecast', false), mk('diff', signDiff)];
}

export function cellHeader() {
  const C = D.portfolio.cols;
  return h('div', { class: 'grid hd gcell' },
    h('span'), h('span', { class: 'r' }, C.plan), h('span', { class: 'r' }, C.fact),
    h('span', { class: 'r' }, C.forecast), h('span', { class: 'r' }, C.diff));
}

export function cellRow(label, cell, opts) {
  return h('div', { class: 'grid row gcell' }, h('span', { class: 'lbl' }, label), ...cellSpans(cell, opts));
}

export function table(cols, gridClass, rows, { total = false } = {}) {
  return h('div', null,
    h('div', { class: 'grid hd ' + gridClass }, cols.map((c, i) => h('span', { class: i ? 'r' : '' }, c))),
    rows.map((r, ri) => h('div', { class: 'grid row' + (total && ri === rows.length - 1 ? ' total' : '') + ' ' + gridClass },
      r.map((c, i) => {
        const o = (c && typeof c === 'object' && !(c instanceof Node)) ? c : { text: c };
        return h('span', { class: (i ? 'r ' : 'lbl ') + (o.tone ? toneClass(o.tone) : (i ? '' : 'mut')) }, o.text);
      }))));
}

export function kv(k, v, tone, stack = false) {
  return h('div', { class: 'kv' + (stack ? ' stack' : '') },
    h('span', { class: 'k' }, k), h('span', { class: 'v ' + (tone ? toneClass(tone) : '') }, v));
}

export function linkRow(title, sub, onclick) {
  return h('button', { class: 'link', type: 'button', onclick },
    h('span', { class: 'grow' }, h('span', null, title), sub ? h('small', null, sub) : null),
    icon('forward', SIZE.link));
}

export function stateBox(title, text, retry) {
  return h('div', { class: 'state' },
    h('strong', null, title), text ? h('div', null, text) : null,
    retry ? h('button', { class: 'btn', type: 'button', onclick: retry }, D.retry) : null);
}

export function externalLink(label, url, sub) {
  if (!url || !/^https:\/\//.test(url)) return null;
  return h('a', { class: 'link', href: url, target: '_blank', rel: 'noopener noreferrer' },
    h('span', { class: 'grow' }, h('span', null, label), sub ? h('small', null, sub) : null), h('span', { class: 'mut' }, D.open));
}
