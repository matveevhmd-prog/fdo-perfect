import { h } from '../dom.js';
import { D } from '../dict.js';
import { icon, SIZE } from '../icons.js';
import { num, unitValue, toneClass, shortDate } from '../fmt.js';

// Підпис періоду P-10: якщо між двома сусідніми звітами більше тижня — показуємо інтервал, а не «тиждень» (рішення власника 06.12.2026).
function weekLabel(w) {
  return w.span_weeks > 1 && w.prev_week ? `${shortDate(w.prev_week)}–${shortDate(w.week_start)}` : shortDate(w.week_start);
}
import { pageHead, section, cellHeader, cellRow, foot, linkRow } from '../ui.js';

const ROWS = ['projects', 'workload', 'done_to_spent', 'profit', 'rent_contract', 'kp_sent', 'contracts_signed'];
const SCALE = { profit: 'mln' }; // подання: «Прибуток, млн» (макет)

export function renderPortfolio(env, { navigate, openProjects }) {
  const d = env.data;
  const P = D.portfolio;
  const out = [pageHead(P.title, env.as_of)];

  if (d.plan_year) {
    const rows = ROWS.filter((k) => d.plan_year[k]).map((k) => cellRow(P.rows[k], d.plan_year[k], { scale: SCALE[k] }));
    out.push(section(P.planYear, null, cellHeader(), rows));
  }

  if (Array.isArray(d.weekly_progress)) {
    const W = P.weekCols;
    const rows = d.weekly_progress.map((w) => h('div', { class: 'grid row gweek' },
      h('span', { class: 'mut' }, weekLabel(w)),
      h('span', { class: 'r' }, num(w.budget_uah)),
      h('span', { class: 'r ' + (w.owner_money_uah ? 't-red' : 'mut') }, num(w.owner_money_uah)),
      h('span', { class: 'r ' + (w.idx === null || w.idx === undefined ? 'mut' : toneClass(w.tone_idx)) }, unitValue(w.idx, 'index'))));
    out.push(section(P.ownerMoney, P.ownerMoneySub,
      h('div', { class: 'grid hd gweek' },
        h('span', null, W.week), h('span', { class: 'r' }, W.budget), h('span', { class: 'r' }, W.owner), h('span', { class: 'r' }, W.idx)),
      rows,
      d.weekly_progress_note ? h('div', { class: 'note' }, d.weekly_progress_note) : null,
      foot([...P.ownerMoneyNotes, P.ownerMoneyPortfolioNote])));
  }

  if (d.projects_summary) out.push(projectsBlock(d, navigate, openProjects));
  out.push(h('section', { class: 'card-row' }, linkRow(D.evm.link, D.evm.linkSub, () => navigate('#/evm'))));
  return out;
}

function projectsBlock(d, navigate, open) {
  const s = d.projects_summary;
  const P = D.portfolio;
  const sub = [];
  if (s.below_plan !== undefined) sub.push(`${num(s.below_plan)} ${P.belowPlan}`);
  if (s.in_plan !== undefined) sub.push(`${num(s.in_plan)} ${P.inPlan}`);
  if (s.no_forecast) sub.push(`${num(s.no_forecast)} ${P.noForecast}`);
  const list = h('div', { hidden: !open, id: 'plist' }, (d.projects || []).map((p) => {
    const hasDiff = p.profit_diff !== undefined && p.profit_diff !== null;
    return h('button', { class: 'kv full', type: 'button', onclick: () => navigate(`#/project/${encodeURIComponent(p.id)}`) },
      h('span', { class: 'k t-neutral' }, p.id),
      h('span', { class: 'v ' + toneClass(p.status) }, hasDiff ? unitValue(p.profit_diff, 'uah', { sign: true }) : '—'));
  }));
  const chev = h('span', { class: 'chev' + (open ? ' open' : '') }, icon('chevron', SIZE.row));
  const head = h('button', { class: 'link', type: 'button', 'aria-expanded': String(!!open), onclick: () => {
    const hidden = list.hasAttribute('hidden');
    if (hidden) list.removeAttribute('hidden'); else list.setAttribute('hidden', '');
    chev.classList.toggle('open', hidden);
    head.setAttribute('aria-expanded', String(hidden));
  } },
  h('span', { class: 'grow' }, h('span', null, `${P.projectsTitle} · ${num(s.total)}`), sub.length ? h('small', null, sub.join(', ')) : null),
  chev);
  return h('section', { class: 'sec' }, head, list);
}
