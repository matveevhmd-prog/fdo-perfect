// Піктограми SVG (п. 52: у Mini App емодзі немає). Геометрія — з дошок макета W6.5.
import { svg } from './dom.js';

const A = 'viewBox="0 0 24 24" aria-hidden="true"';
const STROKE = 'fill="none" stroke="currentColor" stroke-width="1.4" stroke-linecap="round" stroke-linejoin="round"';

const MAP = {
  portfolio: (s) => `<svg width="${s}" height="${s}" ${A} fill="currentColor"><path d="M3 4h8v8H3zM13 4h8v5h-8zM13 11h8v9h-8zM3 14h8v6H3z"/></svg>`,
  projects: (s) => `<svg width="${s}" height="${s}" ${A} ${STROKE}><rect x="3" y="5" width="18" height="14" rx="3"/><path d="M3 10h18"/></svg>`,
  brief: (s) => `<svg width="${s}" height="${s}" ${A} ${STROKE}><circle cx="12" cy="12" r="4"/><path d="M12 2.5v3M12 18.5v3M2.5 12h3M18.5 12h3M5.3 5.3l2 2M16.7 16.7l2 2M18.7 5.3l-2 2M7.3 16.7l-2 2"/></svg>`,
  chat: (s) => `<svg width="${s}" height="${s}" ${A} ${STROKE}><path d="M21 12a8 8 0 0 1-11.6 7.1L4 20l1-4.6A8 8 0 1 1 21 12z"/></svg>`,
  chevron: (s) => `<svg width="${s}" height="${s}" ${A} fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M6 9l6 6 6-6"/></svg>`,
  forward: (s) => `<svg width="${s}" height="${s}" ${A} fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round"><path d="M9 6l6 6-6 6"/></svg>`,
  clip: (s) => `<svg width="${s}" height="${s}" ${A} ${STROKE}><path d="M20 11l-8.5 8.5a5 5 0 0 1-7-7L13 4a3.5 3.5 0 0 1 5 5l-8.5 8.5a2 2 0 0 1-3-3L14 7"/></svg>`,
  mic: (s) => `<svg width="${s}" height="${s}" ${A} ${STROKE}><rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3"/></svg>`,
};

export const SIZE = { nav: 26, row: 22, input: 22, link: 20 };

export function icon(name, size = SIZE.row) {
  const f = MAP[name];
  return f ? svg(f(size)) : document.createTextNode('');
}

// Двосерійний лінійний графік (шкала кроком 15, 12 точок максимум; viewBox як у дошці Project.dc.html). series: [[a, b], …]
export function lineChart(series, ariaLabel, fmt) {
  const flat = series.flat();
  const lo = Math.floor(Math.min(...flat) / 15) * 15;
  const hi = Math.max(lo + 15, Math.ceil(Math.max(...flat) / 15) * 15);
  const X0 = 12; const X1 = 338;
  const px = (i) => (X0 + (i * (X1 - X0)) / (series.length - 1)).toFixed(1);
  const py = (v) => 130 - ((v - lo) / (hi - lo)) * 110;
  const pts = (k) => series.map((x, i) => `${px(i)},${py(x[k]).toFixed(1)}`).join(' ');
  const end = series[series.length - 1];
  const f = 'font-family="Inter, sans-serif"';
  return svg(`<svg viewBox="0 0 350 150" width="100%" height="150" role="img" aria-label="${ariaLabel}" style="display:block">
<line x1="0" y1="130" x2="350" y2="130" stroke="var(--line)" stroke-width="1"/><line x1="0" y1="75" x2="350" y2="75" stroke="var(--line)" stroke-width="1"/><line x1="0" y1="20" x2="350" y2="20" stroke="var(--line)" stroke-width="1"/>
<polyline points="${pts(0)}" fill="none" stroke="var(--ink)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<polyline points="${pts(1)}" fill="none" stroke="var(--blue)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/>
<circle cx="${X1}" cy="${py(end[0]).toFixed(1)}" r="5" fill="var(--ink)"/><circle cx="${X1}" cy="${py(end[1]).toFixed(1)}" r="5" fill="var(--blue)"/>
<text x="326" y="${(py(end[0]) - 9).toFixed(1)}" font-size="12" fill="var(--mut)" ${f} text-anchor="end">${fmt(end[0])}</text>
<text x="326" y="${(py(end[1]) + 21).toFixed(1)}" font-size="12" fill="var(--mut)" ${f} text-anchor="end">${fmt(end[1])}</text>
<text x="0" y="14" font-size="11" fill="var(--mut)" ${f}>${hi}%</text><text x="0" y="124" font-size="11" fill="var(--mut)" ${f}>${lo}%</text></svg>`);
}
