import { h } from '../dom.js';
import { D } from '../dict.js';
import { num, unitValue, toneClass } from '../fmt.js';
import { pageHead, section, kv } from '../ui.js';

const B = D.brief;

function sec(doc, id) { return (doc.sections || []).find((s) => s.id === id); }

export function renderBrief(env) {
  const doc = env.data;
  const meta = doc.meta || {};
  const out = [pageHead(B.title, env.as_of || meta.data_date)];

  // Стан портфеля
  const st = [];
  if (meta.projects_total !== undefined) st.push(kv(B.projectsInWork, num(meta.projects_total)));
  const flags = (doc.counts || {}).flags || {};
  Object.keys(B.flags).forEach((k) => { if (flags[k] !== undefined) st.push(kv(B.flags[k], num(flags[k]), flags[k] ? 'red' : null)); });
  const lc = (meta.report_dates || {}).last_closed_week;
  if (lc) st.push(kv(B.reports, `${num(lc.reported)} ${B.of} ${num(lc.total)}`));
  const pf = sec(doc, 'portfolio');
  if (pf) pf.rows.forEach((r) => { const line = portfolioRow(r); if (line) st.push(line); });
  out.push(section(B.state, null, ...st));

  // Rework — показується завжди; при zero — нулі (п. 54)
  const rw = sec(doc, 'rework');
  if (rw) out.push(reworkBlock(rw));

  // Усі проєкти
  const pr = sec(doc, 'projects');
  if (pr) out.push(section(B.projects, B.projectsSub, (pr.items || []).map((p) => projectRow(p))));

  // План дій на день
  const ac = sec(doc, 'actions');
  if (ac) out.push(actionsBlock(ac));
  return out;
}

function portfolioRow(r) {
  if (r.no_forecast) return null;
  if (r.ref === 'P-11') return kv(r.label, `${num(r.n)} · ${unitValue(r.sum, 'uah', { sign: true })} грн`, r.color);
  if (r.ref === 'P-05') {
    return h('div', { class: 'item' },
      h('div', { class: 'kv plain' }, h('span', null, r.label), h('span', { class: 'v ' + toneClass(r.color) }, `${unitValue(r.diff, 'uah', { sign: true })} грн`)),
      h('div', { class: 'note tight' }, `${B.planWord} ${num(r.plan)} · ${B.forecastWord} ${num(r.forecast)}`));
  }
  if (r.forecast_pct !== undefined) {
    return h('div', { class: 'item' },
      h('div', { class: 'kv plain' }, h('span', null, r.label), h('span', { class: 'v ' + toneClass(r.color_plan) }, unitValue(r.diff_pp, 'pp', { sign: true }))),
      h('div', { class: 'note tight' }, `${B.planWord} ${unitValue(r.plan_pct, 'pct')} · ${B.forecastWord} ${unitValue(r.forecast_pct, 'pct')}`));
  }
  return null;
}

function reworkBlock(rw) {
  const kids = [];
  if (rw.zero || !(rw.items || []).length) {
    kids.push(kv(B.reworkStages, unitValue(0, 'pcs')));
    kids.push(kv(B.reworkHours, unitValue(0, 'hours')));
    kids.push(kv(B.reworkCost, `${unitValue(0, 'uah')} грн`));
  } else {
    kids.push(kv(B.reworkStages, num(rw.items.length)));
    rw.items.forEach((i) => {
      kids.push(h('div', { class: 'item' },
        kv(`${i.project_id} · ${i.stage}`, `${unitValue(i.ready_before, 'pct')} → ${unitValue(i.ready_now, 'pct')}`),
        kv(B.reworkHours, unitValue(i.hours_after, 'hours')),
        kv(B.reworkCost, `${unitValue(i.cost_uah, 'uah')} грн`),
        kv(D.kosh.funding[i.payer] || i.payer || '', `${unitValue(i.cost_uah, 'uah')} грн`)));
    });
  }
  return section(B.rework, null, ...kids);
}

function projectRow(p) {
  let sub;
  if (p.group === 'in_plan') sub = B.inPlanLine;
  else if (p.group === 'no_forecast') sub = B.noForecastLine;
  else sub = (p.flags || []).map((f) => B.flagShort[f] || f).join(', ');
  const hasDiff = p.profit_diff !== null && p.profit_diff !== undefined;
  return h('div', { class: 'item' },
    h('div', { class: 'kv plain' },
      h('span', { class: 't-neutral' }, `${p.order_key !== undefined ? String(p.order_key).padStart(2, '0') + '  ' : ''}${p.project_id}`),
      h('span', { class: 'v ' + (hasDiff ? toneClass(p.color) : 'mut') }, hasDiff ? unitValue(p.profit_diff, 'uah', { sign: true }) : '—')),
    h('div', { class: 'note tight ' + (p.group === 'in_plan' ? 't-green' : '') }, sub));
}

function lines(arr) {
  return h('div', { class: 'lines' }, (arr || []).map((l) => h('span', { class: toneClass(l.color) }, l.text)));
}

function actionsBlock(ac) {
  const items = (ac.items || []).map((it) => {
    const a = it.action || {};
    const typeLabel = B.types[a.type] || a.type || '';
    return h('div', { class: 'item' },
      h('div', { class: 'item-head' },
        h('span', { class: 'dot ' + (it.marker === 'red' ? 'red' : it.marker === 'green' ? 'green' : '') }),
        h('b', null, `${it.rank}. ${it.project_id}`),
        h('span', { class: 'mut' }, it.headline ? `· ${it.headline}` : '')),
      h('div', { class: 'lab' }, B.insight), lines(it.insight),
      (it.impact || []).length ? [h('div', { class: 'lab' }, B.impact), lines(it.impact)] : null,
      h('div', { class: 'act' },
        h('span', { class: 'who' }, a.to_role || ''), a.type ? h('span', { class: 'chipx' }, typeLabel) : null,
        a.template_text ? h('details', null, h('summary', null, B.ready), h('pre', { class: 'tpl' }, a.template_text)) : null));
  });
  const kids = [...items];
  const tail = ac.tail || {};
  const tailItems = [...(tail.waiting || []), ...(tail.other || [])];
  if (tailItems.length) {
    kids.push(h('details', { class: 'item' },
      h('summary', null, `${B.waiting} · ${num(tailItems.length)}`),
      h('div', { class: 'lines gap' }, tailItems.map((t) => h('span', null, `${t.project_id}: ${t.quote}`)))));
  }
  return section(B.actions, null, ...kids);
}
