import { h } from '../dom.js';
import { D } from '../dict.js';
import { num, unitValue, toneClass } from '../fmt.js';
import { pageHead, section } from '../ui.js';

// Окрема сторінка «Проєкти» (рішення власника 05.12.2026, варіант А): ті самі рядки, що в згорнутому списку Портфеля
// (код проєкту і різниця прибутку з планом, тон рахує SQL, п. 15, 48); тап відкриває картку проєкту. Нових показників немає.
export function renderProjects(env, { navigate }) {
  const d = env.data;
  const P = D.portfolio;
  const s = d.projects_summary || {};
  const sub = [];
  if (s.below_plan !== undefined) sub.push(`${num(s.below_plan)} ${P.belowPlan}`);
  if (s.in_plan !== undefined) sub.push(`${num(s.in_plan)} ${P.inPlan}`);
  if (s.no_forecast) sub.push(`${num(s.no_forecast)} ${P.noForecast}`);
  const rows = (d.projects || []).map((p) => {
    const hasDiff = p.profit_diff !== undefined && p.profit_diff !== null;
    return h('button', { class: 'kv full', type: 'button', onclick: () => navigate(`#/project/${encodeURIComponent(p.id)}`) },
      h('span', { class: 'k t-neutral' }, p.id),
      h('span', { class: 'v ' + toneClass(p.status) }, hasDiff ? unitValue(p.profit_diff, 'uah', { sign: true }) : '—'));
  });
  return [pageHead(`${D.nav.projects} · ${num(s.total !== undefined ? s.total : rows.length)}`, env.as_of),
    section(null, sub.join(', ') || null, ...rows)];
}
