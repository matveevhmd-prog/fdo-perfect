import { h } from '../dom.js';
import { D } from '../dict.js';
import { num, unitValue, toneClass, shortDate, isoDate } from '../fmt.js';
import { lineChart } from '../icons.js';
import { pageHead, section, cellRow, table, kv, linkRow, externalLink, foot } from '../ui.js';
import { evmSlot } from './evm.js';

const MONEY_SCALE = { profit: 'k', cost: 'k', team: 'k', sub: 'k' }; // макет: «тис. грн»

export function renderProject(env, { navigate }) {
  const d = env.data;
  const Pj = D.project;
  const pid = env.project_id;
  const out = [pageHead(`${Pj.card} ${pid || ''}`.trim(), env.as_of, D.stateAsOf)];

  // 1. Шапка: гроші або примітка для виконавця
  const head = [];
  if (d.header && d.header.profit_forecast) {
    const pf = d.header.profit_forecast;
    const tone = pf.tone || {};
    head.push(h('div', { class: 'kv stack' },
      h('span', { class: 'k' }, Pj.profitForecast),
      h('span', { class: 'v' },
        h('span', { class: 'big ' + toneClass(tone.value) }, unitValue(pf.value, 'uah', { sign: false }), ' грн'),
        h('div', { class: 'small ' + toneClass(tone.to_plan) }, `${unitValue(pf.to_plan, 'uah', { sign: true })} грн ${Pj.toPlan}`))));
  }
  if (d.header && Array.isArray(d.header.money_table) && d.header.money_table.length) {
    head.push(h('div', { class: 'grid hd gcell' }, Pj.moneyCols.map((c, i) => h('span', { class: i ? 'r' : '' }, c))));
    d.header.money_table.forEach((r) => head.push(cellRow(Pj.moneyRows[r.row] || r.label || '', r, { scale: MONEY_SCALE[r.row] })));
  }
  if (d.header && d.header.money_hidden_note) head.push(h('div', { class: 'note' }, d.header.money_hidden_note));
  if (head.length) out.push(section(null, null, ...head));

  if (d.spent_ready) {
    const wk = Array.isArray(d.spent_ready.weeks) ? d.spent_ready.weeks.filter((x) => typeof x.spent_pct === 'number' && typeof x.ready_pm_pct === 'number') : [];
    out.push(section(Pj.spentReady, null, wk.length >= 2 ? weeklyChart(wk) : [meter(Pj.spent, d.spent_ready.spent_pct), meter(Pj.ready, d.spent_ready.ready_pm_pct)]));
  }

  if (d.etc) out.push(etcBlock(d.etc));
  if (d.deadlines) out.push(deadlinesBlock(d.deadlines));
  if (d.owner_money) out.push(ownerMoneyBlock(d.owner_money));
  if (d.acts) out.push(actsBlock(d.acts));
  out.push(blockerBlock(d));
  out.push(evmSlot(pid)); // EVM (класичний): окремий запит page=evm; після «Акти й оплати» і блокера, перед RACI

  const links = [];
  links.push(linkRow(Pj.raci, null, () => navigate(`#/raci/${encodeURIComponent(pid)}`)));
  out.push(h('section', { class: 'card-row' }, links));
  if (d.koshtorys_link || env.role === 'executor') {
    out.push(h('section', { class: 'card-row' }, linkRow(Pj.koshtorys, null, () => navigate(`#/koshtorys/${encodeURIComponent(pid)}`))));
  }
  if (d.documents) out.push(h('section', { class: 'card-row' }, documentRows(d.documents)));
  return out;
}

// «Договір» і «Додаткові угоди, N» під «Кошторис проєкту» (п. 41, 53): посилання на першоджерело або «не додано».
function docRow(title, sub, url) {
  const Pj = D.project;
  if (url && /^https:\/\//.test(url)) return externalLink(title, url, sub);
  return h('div', { class: 'link' },
    h('span', { class: 'grow' }, h('span', null, title), sub ? h('small', null, sub) : null),
    h('span', { class: 'mut' }, Pj.notAdded));
}

function documentRows(docs) {
  const Pj = D.project;
  const c = docs.contract || null;
  const add = docs.addenda || { count: 0, items: [] };
  const items = Array.isArray(add.items) ? add.items : [];
  const rows = [docRow(Pj.contractLink, c && c.signed_date ? isoDate(c.signed_date) : null, c && c.url)];
  if (!add.count) {
    rows.push(docRow(Pj.addendaLink, null, null));
  } else {
    rows.push(h('div', { class: 'link' }, h('span', { class: 'grow' }, h('span', null, `${Pj.addendaLink}, ${add.count}`))));
    items.forEach((a) => rows.push(docRow(
      `${Pj.addendumNo} ${a.number}`,
      [a.agreement_date ? isoDate(a.agreement_date) : null, Pj.addendumStatus[a.status] || a.status].filter(Boolean).join(' · '),
      a.url)));
  }
  return rows;
}

const MONTHS = ['січ', 'лют', 'бер', 'кві', 'тра', 'чер', 'лип', 'серп', 'вер', 'жов', 'лис', 'гру'];
function dayMonth(v) {
  const m = /^(\d{4})-(\d{2})-(\d{2})/.exec(String(v || ''));
  return m ? `${Number(m[3])} ${MONTHS[Number(m[2]) - 1]}` : '';
}

// Графік за дошкою Project.dc.html: лінії «Витрачено» (E-01) і «Готовність ПМа» (E-02) по тижнях знімків; геометрія — у icons.js.
function weeklyChart(wk) {
  const Pj = D.project;
  const last = wk[wk.length - 1];
  const pc = (v) => `${num(v, { max: 1 })}%`;
  const label = `${Pj.chartAria}: ${Pj.spent.toLowerCase()} ${pc(wk[0].spent_pct)} → ${pc(last.spent_pct)}, ${Pj.ready.toLowerCase()} ${pc(wk[0].ready_pm_pct)} → ${pc(last.ready_pm_pct)}`;
  return [
    lineChart(wk.map((x) => [x.spent_pct, x.ready_pm_pct]), label, pc),
    h('div', { class: 'chart-axis' }, h('span', null, dayMonth(wk[0].week_start)), h('span', null, dayMonth(last.week_start))),
    h('div', { class: 'chart-legend' },
      h('span', null, h('i', { class: 'sw sw-ink' }), Pj.spent),
      h('span', null, h('i', { class: 'sw sw-blue' }), Pj.ready)),
  ];
}

function meter(label, pct) {
  const w = typeof pct === 'number' ? Math.max(0, pct) : 0;
  return h('div', { class: 'meter' },
    h('div', { class: 'lbl' }, h('span', null, label), h('span', { class: 't-neutral' }, unitValue(pct, 'pct'))),
    h('div', { class: 'track' }, h('div', { class: 'fill', style: `width:${w}%` })));
}

function etcBlock(etc) {
  const Pj = D.project;
  const bars = Array.isArray(etc.bars) ? etc.bars : [];
  const maxTotal = bars.reduce((m, b) => Math.max(m, b.total || 0), 0) || 1; // одна шкала для обох смуг (п. 53)
  const kids = [];
  kids.push(h('div', { class: 'etc-top' },
    h('span', { class: 'mut' }, Pj.etcSub),
    h('span', { class: 'big ' + toneClass((etc.tone || {}).gap) }, unitValue(etc.gap_hours, 'hours', { sign: true }), etc.gap_hours === null || etc.gap_hours === undefined ? '' : ` ${Pj.hoursUnit}`)));

  bars.forEach((b) => {
    const label = b.kind === 'plan' ? Pj.barPlan : Pj.barForecast;
    const segs = [];
    if (b.spent) segs.push({ cls: 'spent', v: b.spent, cap: Pj.spentCap });
    if (b.left) segs.push({ cls: b.kind === 'plan' ? 'left-plan' : 'left-forecast', v: b.left, cap: Pj.leftCap });
    if (b.overrun) segs.push({ cls: 'over', v: b.overrun, cap: Pj.overCap });
    const sum = segs.reduce((s, x) => s + x.v, 0) || 1;
    const widthPct = ((b.total || sum) / maxTotal) * 100;
    kids.push(h('div', { class: 'bar-block' },
      h('div', { class: 'bar-title' }, label),
      b.kind === 'plan' ? h('div', { class: 'bar-end', style: `width:${widthPct}%` }, h('span', null, `${num(b.total, { max: 1 })} ${Pj.hoursUnit}`)) : null,
      h('div', { class: 'bar', style: `width:${widthPct}%` }, segs.map((x) => h('div', { class: 'seg-col', style: `flex-grow:${x.v}` },
        h('div', { class: 'seg ' + x.cls }, num(x.v, { max: 1 })),
        h('div', { class: 'seg-cap' }, x.cap))))));
  });

  if (Array.isArray(etc.stages) && etc.stages.length) {
    const rows = etc.stages.map((s) => [s.stage, ...cellTexts(s)]);
    if (etc.total) rows.push([Pj.total, ...cellTexts(etc.total)]);
    kids.push(h('h3', { class: 'h3' }, Pj.byStage));
    kids.push(table(Pj.stageCols, 'gstage', rows, { total: !!etc.total }));
  }
  kids.push(foot(Pj.etcNotes));
  return section(Pj.etc, null, ...kids);
}

function cellTexts(c) {
  const t = c.tone || {};
  const f = (k, sign) => ({ text: unitValue(c[k], c.unit || 'hours', { sign }), tone: t[k] });
  return [f('plan', false), f('fact', false), f('forecast', false), f('diff', true)];
}

function deadlinesBlock(dl) {
  const Pj = D.project;
  const rows = (dl.stages || []).map((s) => [
    s.stage,
    { text: shortDateYear(s.plan_date), tone: s.plan_date ? 'green' : null },
    shortDateYear(s.forecast_date),
    { text: s.diff_days === null || s.diff_days === undefined ? '—' : unitValue(s.diff_days, 'days', { sign: true }), tone: s.diff_days === null || s.diff_days === undefined ? null : (s.diff_days < 0 ? 'red' : 'green') },
    unitValue(s.ready_pct, 'pct'),
  ]);
  return section(Pj.deadlines, Pj.deadlinesSub, table(Pj.deadlineCols, 'gdead', rows), foot(Pj.deadlineNotes));
}

function shortDateYear(v) {
  if (!v) return '—';
  const s = isoDate(v);
  return s === '—' ? s : s.slice(0, 6) + s.slice(8); // ДД.ММ.РР
}

function ownerMoneyBlock(om) {
  const P = D.portfolio;
  const W = P.weekCols;
  return section(P.ownerMoney, P.ownerMoneySub,
    h('div', { class: 'grid hd gweek' }, h('span', null, W.week), h('span', { class: 'r' }, W.budget), h('span', { class: 'r' }, W.owner), h('span', { class: 'r' }, W.idx)),
    (om.weeks || []).map((w) => h('div', { class: 'grid row gweek' },
      h('span', { class: 'mut' }, shortDate(w.week_start)),
      h('span', { class: 'r' }, num(w.budget_uah)),
      h('span', { class: 'r ' + (w.owner_money_uah ? 't-red' : 'mut') }, num(w.owner_money_uah)),
      h('span', { class: 'r ' + (w.idx === null || w.idx === undefined ? 'mut' : toneClass(w.tone_idx)) }, unitValue(w.idx, 'index')))),
    foot(P.ownerMoneyNotes));
}

function actsBlock(a) {
  const Pj = D.project;
  const row = (label, c) => {
    if (!c) return null;
    const t = c.tone || {};
    const cellOf = (k, sign) => h('span', { class: 'r ' + toneClass(t[k]) }, unitValue(c[k], c.unit || 'index', { sign }));
    return h('div', { class: 'grid row gacts' }, h('span', { class: 'lbl' }, label), cellOf('plan', false), cellOf('fact', false), cellOf('diff', true));
  };
  const kids = [
    h('div', { class: 'grid hd gacts' }, Pj.actsCols.map((c, i) => h('span', { class: i ? 'r' : '' }, c))),
    row(Pj.actsToPlan, a.acts_to_plan),
    row(Pj.paidToActs, a.paid_to_acts),
  ];
  if (a.nearest) {
    kids.push(kv(Pj.nearestAct, `${a.nearest.stage} · ${isoDate(a.nearest.date)}`));
    kids.push(kv(Pj.actProbability, `${num(a.nearest.probability_of_10)} ${Pj.outOf}`));
  }
  kids.push(foot(Pj.actsNotes));
  return section(Pj.acts, null, ...kids);
}

function blockerBlock(d) {
  const Pj = D.project;
  const kids = [];
  if (d.blocker) {
    const b = d.blocker;
    const txt = b.none ? Pj.blockerNone : [(b.types || []).join(', '), b.days !== null && b.days !== undefined ? unitValue(b.days, 'days') : null].filter(Boolean).join(' · ');
    kids.push(kv(Pj.blocker, txt || Pj.blockerNone));
    if (!b.none && b.need) kids.push(kv('', b.need, null, true));
  }
  if (d.doc_probability) kids.push(kv(Pj.docProbability, `${num(d.doc_probability.value)} ${Pj.outOf}`)); // нейтрально: жовтого немає (п. 53)
  if (d.help_text) kids.push(kv(Pj.helpNeeded, d.help_text, null, true));
  if (!kids.length) return null;
  return section(Pj.blockerDocs, null, ...kids);
}
